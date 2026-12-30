import Foundation
import HRTDBDomain

extension EstimationResult {
  private func assess(_ report: LabReport, _ item: LabItem) -> LabDiagnostic {
    let cutoff = request.asOf
    let collected = report.collectionTime.map { Instant(date: report.collectionDate, time: $0) }
    let issued = report.reportDate.flatMap { date in
      report.reportTime.map { Instant(date: date, time: $0) }
    }
    func diagnostic(_ reason: LabDisposition, _ value: Double? = nil) -> LabDiagnostic {
      .init(itemId: item.id, collectedAt: collected, disposition: reason, observed: value)
    }
    if [collected, issued, report.createdAt, item.createdAt].compactMap({ $0 }).contains(where: {
      $0 > cutoff
    }) || [report.archivedAt, item.archivedAt].compactMap({ $0 }).contains(where: { $0 <= cutoff })
    {
      return diagnostic(.notAvailableAtCutoff)
    }
    for (created, updated) in [
      (item.createdAt, item.updatedAt), (report.createdAt, report.updatedAt),
    ] {
      if created.ticks == 0 || updated > cutoff || (updated.ticks > 0 && updated < created)
        || (item.reviewedAt ?? cutoff) > cutoff
      {
        return diagnostic(.versionUnverifiable)
      }
    }
    guard request.calibration != .none else { return diagnostic(.notRequested) }
    guard let collected else { return diagnostic(.unknownCollectionTime) }
    guard let issued, issued >= collected else { return diagnostic(.unknownOrInvalidReportTime) }
    guard item.reportId == report.id else { return diagnostic(.mismatchedReport) }
    guard ["", "BLOOD", "SERUM", "PLASMA"].contains(report.specimen?.normalized ?? "") else {
      return diagnostic(.unsupportedSpecimen)
    }
    guard item.calibrationReview != .excluded else { return diagnostic(.excludedByReview) }
    guard let n = item.value, n > 0, n >= item.detectionLimit ?? 0,
      n >= item.quantificationLimit ?? 0, !"<>≤≥".contains(item.reportedValue?.trimmed.first ?? " ")
    else { return diagnostic(.nonQuantitativeResult) }
    guard let source = item.unit,
      let value = try? source.convert(
        n, to: unit,
        molecularWeight: request.target == .estradiol
          ? MolecularWeights.estradiol : MolecularWeights.testosterone
      ).scalar
    else { return diagnostic(.unsupportedUnit) }
    guard value > request.baseline ?? 0 else { return diagnostic(.atOrBelowBaseline, value) }
    guard collected.ticks < firstGap, collected.ticks < plannedWear else {
      return diagnostic(.incompleteDoseHistory, value)
    }
    let threshold =
      request.calibrationOptions.minimumDrugContribution ?? (request.target == .estradiol ? 1 : 5)
    return diagnostic(sum(collected, 1) < threshold ? .insufficientDrugContribution : .used, value)
  }
  mutating func calibrate(_ reports: [LabReport]) throws {
    var ids = Set<UUID>()
    for report in reports where report.profileId == request.profileId {
      for item in report.items where item.markerId == request.labMarkerId {
        guard ids.insert(item.id).inserted else { throw HRTError.invalidRequest }
        let entry = assess(report, item)
        labDiagnostics.append(entry)
      }
    }
    labDiagnostics.sort {
      ($0.collectedAt?.ticks ?? -1, $0.itemId.uuidString) < (
        $1.collectedAt?.ticks ?? -1, $1.itemId.uuidString
      )
    }
    guard request.calibration != .none else { return }
    let samples = labDiagnostics.filter { $0.disposition == .used }
    guard !samples.isEmpty else {
      calibrationStatus = .noInformativeSamples
      if request.calibration == .amplitudeAndAbsorption {
        absorptionEvidence = .noInformativeSamples
      }
      return
    }
    let options = request.calibrationOptions
    var weights = [Double]()
    var clusters = 0
    while weights.count < samples.count {
      let start = weights.count
      var end = start + 1
      while end < samples.count,
        samples[end].collectedAt!.hours(since: samples[start].collectedAt!)
          < options.sampleClusterHours
      { end += 1 }
      weights += Array(repeating: 1 / Double(end - start), count: end - start)
      clusters += 1
    }
    independentSampleClusters = clusters
    let solver = CalibrationSolver(curve: self, samples: samples, weights: weights)
    let fit = solver.fit()
    amplitude = exp(fit.amplitude)
    depotAbsorption = exp(fit.rate)
    amplitudeAtBound = abs(fit.amplitude) >= log(options.maximumAmplitudeFold) - 1e-6
    absorptionEvidence = fit.evidence
    calibrationStatus =
      fit.evidence == .identified
      ? .amplitudeAndAbsorptionFitted
      : fit.evidence == .notRequested ? .amplitudeFitted : .absorptionNotIdentifiable
    for i in appliedParameters.indices where appliedParameters[i].parameters.route.depot {
      appliedParameters[i].parameters.fastRate *= depotAbsorption
      appliedParameters[i].parameters.slowRate *= depotAbsorption
    }
    for i in labDiagnostics.indices where labDiagnostics[i].disposition == .used {
      let prediction = at(labDiagnostics[i].collectedAt!).total
      labDiagnostics[i].predicted = prediction
    }
  }
}

private struct CalibrationSolver {
  let curve: EstimationResult, samples: [LabDiagnostic], weights: [Double]
  var options: CalibrationOptions { curve.request.calibrationOptions }
  func refine(_ lower: Double, _ upper: Double, _ loss: (Double) -> Double) -> Double {
    var l = lower
    var r = upper
    for _ in 0..<36 {
      let a = (2 * l + r) / 3
      let b = (l + 2 * r) / 3
      if loss(a) < loss(b) { r = b } else { l = a }
    }
    return (l + r) / 2
  }
  func profile(_ rate: Double) -> (amplitude: Double, loss: Double) {
    let ratios = samples.map {
      log($0.observed! - (curve.request.baseline ?? 0))
        - log(max(curve.sum($0.collectedAt!, exp(rate)), 1e-100))
    }
    let scale = options.logResidualScale
    let limit = log(options.maximumAmplitudeFold)
    func loss(_ a: Double) -> Double {
      var total = 0.0
      for i in ratios.indices {
        let z = (ratios[i] - a) / scale
        total += weights[i] * 5 * log1p(z * z / 4)
      }
      return total
    }
    let count = max(48, Int(ceil(2 * limit / scale)))
    func point(_ i: Int) -> Double { (2 * Double(i) / Double(count) - 1) * limit }
    let losses = (0...count).map { loss(point($0)) }
    var best = (amplitude: point(0), loss: losses[0])
    for i in losses.indices {
      let l = max(i - 1, 0)
      let r = min(i + 1, count)
      guard losses[i] <= losses[l], losses[i] <= losses[r] else { continue }
      let a = refine(point(l), point(r), loss)
      if losses[i] < best.loss { best = (point(i), losses[i]) }
      if loss(a) < best.loss { best = (a, loss(a)) }
    }
    return best
  }
  func fit() -> (amplitude: Double, rate: Double, evidence: AbsorptionDiagnostic) {
    let base = profile(0).amplitude
    guard curve.request.calibration == .amplitudeAndAbsorption else {
      return (base, 0, .notRequested)
    }
    guard curve.independentSampleClusters >= options.minimumAbsorptionClusters else {
      return (base, 0, .tooFewIndependentSamples)
    }
    guard
      samples.contains(where: { s in
        curve.appliedParameters.contains {
          $0.parameters.route.depot
            && $0.concentration(s.collectedAt!, 1, curve.volumeWeight(at: s.collectedAt!)) > 0
        }
      })
    else { return (base, 0, .noDepotContribution) }
    let limit = log(options.maximumAbsorptionFold)
    let step = limit / 24
    let grid = (0...48).map { (Double($0) / 24 - 1) * limit }
    let losses = grid.map { profile($0).loss }
    let best = losses.indices.min { losses[$0] < losses[$1] }!
    let support = losses.indices.filter { losses[$0] <= losses[best] + 3.84 }
    guard let l = support.first, let r = support.last, l > 0, r < 48 else {
      return (base, 0, .searchBoundReached)
    }
    guard support.count == r - l + 1 else { return (base, 0, .multipleSupportedRegions) }
    guard grid[r] - grid[l] < log(4) else { return (base, 0, .broadSupport) }
    let rate = refine(grid[best] - step, grid[best] + step) { profile($0).loss }
    let amplitude = profile(rate).amplitude
    guard abs(amplitude) < log(options.maximumAmplitudeFold) - 1e-6 else {
      return (base, 0, .amplitudeAtBound)
    }
    return (amplitude, rate, .identified)
  }
}
