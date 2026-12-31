import Foundation
import HRTDBDomain

public struct DoseDiagnostic: Sendable {
  public let logId: UUID, issue: DoseIssue, code: String?
}
public struct LabDiagnostic: Sendable {
  public let itemId: UUID, collectedAt: Instant?, disposition: LabDisposition, observed: Double?
  public internal(set) var availableAt: Instant?
  public internal(set) var predicted: Double?
  public var residual: Double? {
    guard let predicted, let observed else { return nil }
    return observed - predicted
  }
}
public struct ConcentrationEstimate: Sendable {
  public let at: Instant, exogenous: Double, total: Double?, hasIncompleteHistory: Bool,
    usesPlannedWear: Bool
}
public struct EstimationResult: Sendable {
  public var modelVersion: String { "1.7.0" }
  public var calibrationVersion: String { "2.0.0" }
  public internal(set) var request: EstimationRequest
  public let parameterSet: ParameterSetInfo
  public var unit: LabUnit {
    switch request.target {
    case .estradiol: .pgPerMl
    case .testosterone: .ngPerDl
    case .cyproteroneAcetate, .bicalutamide: .ngPerMl
    }
  }
  public internal(set) var calibrationStatus = CalibrationStatus.notRequested,
    absorptionEvidence = AbsorptionDiagnostic.notRequested
  public internal(set) var amplitude = 1.0, depotAbsorption = 1.0, independentSampleClusters = 0,
    amplitudeAtBound = false
  public internal(set) var doseDiagnostics = [DoseDiagnostic](), labDiagnostics = [LabDiagnostic](),
    appliedParameters = [AppliedDoseParameters]()
  var timeline: [FitSnapshot] = []
  var population: [AppliedDoseParameters] = []
  let weights: WeightHistory
  var firstGap = Int64.max, plannedWear = Int64.max
  func volumeWeight(at time: Instant) -> Double {
    let kg = weights.at(time)
    let floorKg = 45.0
    let blendKg = 3.0
    guard parameterSet.id == "Kira", request.target == .estradiol, kg < floorKg + blendKg
    else { return kg }
    if kg <= floorKg { return floorKg }
    // Kira's cubic joins the constant floor to the linear weight curve with matching slopes.
    let u = (kg - floorKg) / blendKg
    return floorKg + blendKg * (2 * u * u - u * u * u)
  }

  func sum(_ time: Instant, _ rate: Double) -> Double {
    let weight = volumeWeight(at: time)
    return appliedParameters.reduce(0) { $0 + $1.concentration(time, rate, weight) }
  }
  public func at(_ time: Instant) -> ConcentrationEstimate {
    let partial = time.ticks >= firstGap
    let x = snapshot(at: time).predict(self, time)
    let baseline = request.target.isAntiandrogen ? 0 : request.baseline
    return .init(
      at: time, exogenous: x, total: partial ? nil : baseline.map { $0 + x },
      hasIncompleteHistory: partial, usesPlannedWear: time.ticks >= plannedWear)
  }
}
extension MedicationLog {
  fileprivate var instant: Instant? { time.map { Instant(date: date, time: $0) } }
  fileprivate var dayStart: Int64 { Int64(date.dayNumber) * Instant.day }

  fileprivate func hasUnverifiableVersion(at cutoff: Instant) -> Bool {
    createdAt.ticks == 0 || updatedAt > cutoff || (updatedAt.ticks > 0 && updatedAt < createdAt)
  }

  fileprivate func removalTime(for start: MedicationLog, cutoff: Instant) -> Instant? {
    guard !hasUnverifiableVersion(at: cutoff), !isTimestampEstimated, route == start.route,
      medicationId == start.medicationId
    else { return nil }
    return instant
  }
}
extension DoseSnapshot {
  fileprivate func matches(_ brand: String) -> Bool {
    !isCompounded && brandName?.normalized == brand.normalized && ingredients.count == 1
  }
  fileprivate func strength(_ code: String, _ unit: MedicationDoseUnit?, _ mg: Decimal) -> Bool {
    guard let items = formulation?.ingredients, items.count == 1, let i = items.first else {
      return false
    }
    return (i.substanceCode ?? substanceCode)?.normalized == code && i.perUnit == unit
      && i.milligramsPerUnit == mg
  }
}
extension EstimationTarget {
  var isAntiandrogen: Bool { self == .cyproteroneAcetate || self == .bicalutamide }
}

public enum HormoneEstimator {
  public static func run(
    _ r: EstimationRequest, medicationLogs: [MedicationLog], labReports: [LabReport] = []
  ) throws -> EstimationResult {
    try Task.checkCancellation()
    try r.validateCalibration()
    let cutoff = r.asOf
    let wearCutoff = r.limitOpenPatchWearToCutoff ? cutoff : nil
    guard
      [r.shbgNmolPerL, r.albuminGPerDl].compactMap({ $0 }).allSatisfy({
        r.target == .testosterone && $0.isFinite && $0 >= 0
      }), r.profileId != .zero, cutoff.ticks > 0, r.bodyWeightKg.isFinite, r.bodyWeightKg >= 1,
      (r.baseline ?? 0).isFinite, (r.baseline ?? 0) >= 0, r.calibrationOptions.valid,
      r.calibration == .none || (r.labMarkerId ?? .zero != .zero && r.baseline != nil),
      let set = ParameterCatalog.availableSets.first(where: {
        $0.info.id.normalized == r.parameterSetId.normalized
      })
    else { throw HRTError.invalidRequest }
    let layered = r.model == .dualDepotWithLayeredGel
    var routes = set.entries
    if layered {
      routes.removeAll { $0.target == .estradiol && $0.route == .transdermalGel }
      if let gel = set.layeredGelRoute { routes.append(gel) }
    }
    routes.removeAll { $0.target != r.target }
    if r.target.isAntiandrogen {
      guard !routes.isEmpty, r.calibration == .none, r.labMarkerId == nil, (r.baseline ?? 0) == 0
      else { throw HRTError.invalidRequest }
    }
    var adjusted = [Int: Set<UUID?>]()
    for a in r.routeAdjustments {
      let indices = routes.indices.filter {
        routes[$0].compoundCode == a.compoundCode && routes[$0].route == a.route
          && routes[$0].patchReleaseMcgPerDay == nil
      }
      guard !indices.isEmpty else { throw HRTError.invalidRequest }
      for i in indices {
        guard a.medicationId != .zero, adjusted[i, default: []].insert(a.medicationId).inserted
        else { throw HRTError.invalidRequest }
        var candidate = routes[i]
        try a.apply(&candidate, layered: layered)
      }
    }
    let logs = medicationLogs.filter { $0.profileId == r.profileId }.sorted {
      ($0.date, $0.time?.description ?? "", $0.id.uuidString) < (
        $1.date, $1.time?.description ?? "", $1.id.uuidString
      )
    }
    guard Set(logs.map(\.id)).count == logs.count else { throw HRTError.invalidRequest }
    let visible = logs.filter {
      $0.createdAt <= cutoff && ($0.archivedAt.map { $0 > cutoff } ?? true)
        && ($0.instant?.ticks ?? $0.dayStart) <= cutoff.ticks
    }
    let starts = Set(
      visible.filter { $0.eventType == .patchApplied && $0.status == .completed }.map(\.id))
    var removals = [UUID: [MedicationLog]]()
    for row in visible
    where row.removal && (row.status == .completed || row.hasUnverifiableVersion(at: cutoff)) {
      if let id = row.startEventId { removals[id, default: []].append(row) }
    }
    let parent =
      switch r.target {
      case .estradiol: "E2"
      case .testosterone: "T"
      case .cyproteroneAcetate: "CPA"
      case .bicalutamide: "BICA"
      }
    var result = EstimationResult(
      request: r, parameterSet: set.info, weights: try WeightHistory(r, logs: logs))
    for row in logs {
      var code: String?
      func warn(_ issue: DoseIssue) {
        result.doseDiagnostics.append(.init(logId: row.id, issue: issue, code: code))
      }
      func gap(_ issue: DoseIssue) {
        warn(issue)
        result.firstGap = min(
          result.firstGap,
          row.isTimestampEstimated ? row.dayStart : row.instant?.ticks ?? row.dayStart)
      }
      let future = (row.instant?.ticks ?? row.dayStart) > cutoff.ticks
      if row.createdAt > cutoff || (row.archivedAt.map { $0 <= cutoff } ?? false) {
        if row.createdAt > cutoff && !row.removal && !future { warn(.notAvailableAtCutoff) }
        continue
      }
      if row.updatedAt > cutoff {
        result.firstGap = 0
        warn(.versionUnverifiable)
        continue
      }
      if future { continue }
      if row.removal {
        if !r.target.isAntiandrogen, row.eventType == .patchRemoved, row.status == .completed,
          !starts.contains(row.startEventId ?? .zero)
        {
          result.firstGap = 0
          warn(.unmatchedRemoval)
        }
        continue
      }
      let items = row.snapshot?.ingredients ?? []
      let relevant = items.filter { i in
        if let known = i.conversion?.parentCode ?? HormoneMass.find(i.code)?.parentCode {
          return known == parent
        }
        guard let key = i.code, let substance = MedicationCatalog.find(key) else { return true }
        return substance.code == parent
          || parent == "E2" && ["PEP", "EMP"].contains(substance.code)
      }
      if !items.isEmpty && relevant.isEmpty { continue }
      if row.hasUnverifiableVersion(at: cutoff) {
        gap(.versionUnverifiable)
        continue
      }
      guard row.status == .completed else { continue }
      guard let at = row.instant, !row.isTimestampEstimated else {
        gap(.unknownOrEstimatedTime)
        continue
      }
      guard let s = row.snapshot, !items.isEmpty else {
        gap(.missingDoseSnapshot)
        continue
      }
      let expectedEvent: MedicationEventType =
        switch row.route {
        case .transdermalPatch: .patchApplied
        case .implant: .implantInserted
        default: .administration
        }
      let removalType: MedicationEventType =
        row.eventType == .implantInserted ? .implantRemoved : .patchRemoved
      let ends = (removals[row.id] ?? []).filter { $0.eventType == removalType }
      let end = ends.count == 1 ? ends.first?.removalTime(for: row, cutoff: cutoff) : nil
      for item in relevant {
        code = item.code.map(PkRouteAdjustment.normalizeCode)
        guard let key = code, !key.isEmpty else {
          gap(.unidentifiedIngredient)
          continue
        }
        let release = row.administration.patch?.releaseMcgPerDay ?? s.patchReleaseMcgPerDay
        guard
          var p = routes.first(where: { p in
            p.compoundCode == key && p.route == row.route
              && (p.brandName.map { s.matches($0) } ?? true)
              && (p.strengthMg.map { s.strength(key, p.strengthUnit, $0) } ?? true)
              && (p.patchReleaseMcgPerDay.map { s.patchReleaseMcgPerDay == $0 && release == $0 }
                ?? true)
          }), row.eventType == expectedEvent
        else {
          gap(.unsupportedPreparationOrRoute)
          continue
        }
        let candidates = r.routeAdjustments.lazy.filter {
          $0.compoundCode == key && $0.route == row.route
        }
        let adj =
          candidates.first { $0.medicationId == row.medicationId }
          ?? candidates.first { $0.medicationId == nil }
        try adj?.apply(&p, layered: layered)
        let amount = r.target.isAntiandrogen ? item.compoundMassMg : item.activeEquivalentMg
        var mass = amount?.scalar ?? 0
        var wear: Double?
        var implantInput: Double?
        var implantReleaseHours: Double?
        var gel: AppliedGelParameters?
        var topicalExposure = 1.0
        let vehicle = s.formulation?.vehicle
        let form = s.formulation?.form
        let knownVehicle = vehicle.map(VehicleType.builtIns.contains)
        let knownForm = form.map(PreparationForm.builtIns.contains)
        if knownVehicle == false { warn(.unrecognizedVehicle) }
        if knownForm == false { warn(.unrecognizedPreparationForm) }
        if row.eventType != .patchApplied {
          guard !row.isDoseUnknown, !row.isDoseEstimated, mass > 0 else {
            gap(.unknownOrEstimatedMass)
            continue
          }
        }
        if row.eventType == .patchApplied {
          if let release, release > 0 {
            mass = release.scalar / 24000
            p.fastRate = 0
          } else if release == nil, mass > 0, p.fastRate > 0 {
            guard !row.isDoseUnknown, !row.isDoseEstimated else {
              gap(.unknownOrEstimatedMass)
              continue
            }
          } else {
            gap(.missingReleaseRate)
            continue
          }
          if let end, end > at {
            wear = end.hours(since: at)
          } else if ends.isEmpty, let planned = row.administration.patch?.plannedWearHours,
            planned > 0
          {
            wear = planned.scalar
            warn(.plannedWearUsed)
            result.plannedWear = min(result.plannedWear, at.ticks)
          } else if ends.isEmpty, row.administration.patch?.plannedWearHours == nil {
            if let wearCutoff { result.firstGap = min(result.firstGap, wearCutoff.ticks + 1) }
            warn(.patchWearOpen)
          } else {
            gap(.missingOrInvalidWearInterval)
            continue
          }
          if release == nil { warn(.patchLoadUsed) }
        } else if let defaultHours = p.defaultImplantReleaseHours {
          let inputs = row.estimationInputs.filter {
            $0.algorithmId == r.model.rawValue && $0.name == "ImplantReleaseHours"
          }
          let releaseHours: Double
          if let input = inputs.first {
            guard inputs.count == 1, input.unit == nil || input.unit == "h", input.value > 0
            else { throw HRTError.invalidRequest }
            releaseHours = input.value.scalar
          } else {
            releaseHours = defaultHours
          }
          if ends.isEmpty {
            implantReleaseHours = releaseHours
          } else {
            guard let end, end >= at else {
              gap(.missingOrInvalidWearInterval)
              continue
            }
            // Removal discards the remaining load without increasing the release rate.
            implantReleaseHours = min(releaseHours, end.hours(since: at))
          }
          implantInput = mass / releaseHours
        } else {
          if p.requiresOilVehicle {
            if (knownVehicle == true && vehicle != .oil) || (knownForm == true && form != .solution)
              || (vehicle == nil && (s.medicationId != nil || s.formulation?.vehicleOrBase != nil))
            {
              gap(.unsupportedPreparationOrRoute)
              continue
            }
            if vehicle != .oil { warn(.assumedOilVehicle) }
          }
          if row.route == .transdermalGel {
            if let topical = row.administration.gel?.coApplied, topical != .none {
              if ["Transmtf", "Kira"].contains(set.info.id),
                topical == .sunscreen || topical == .moisturizer
              {
                topicalExposure = topical == .sunscreen ? 0.84 : 1.38
              } else {
                warn(.unmodeledTopicalProduct)
              }
            }
            let allowed: [BodyRegion] =
              [.arm, .upperArm] + (r.target == .estradiol ? [.thigh, .abdomen] : [.shoulder])
            let oyamaScrotal = set.info.id == "Oyama" && key == "E2"
              && row.administration.site?.region == .scrotum
            if oyamaScrotal {
              // Oyama's e2_gel_scrotal is 0.25 versus 0.05 for arm and thigh.
              topicalExposure = 5
            } else if let site = row.administration.site?.region, !allowed.contains(site) {
              warn(.unrecognizedApplicationSite)
            }
            guard let site = row.administration.site?.region,
              (row.administration.gel?.areaCm2 ?? 1) > 0,
              (row.administration.gel?.washAfterHours ?? 0) >= 0
            else {
              gap(.unsupportedGelApplication)
              continue
            }
            if layered && r.target == .estradiol {
              guard
                let g = set.layeredGels?.first(where: {
                  s.matches($0.brandName) && s.strength(key, .gram, $0.strengthMgPerGram)
                })
              else {
                gap(.unsupportedPreparationOrRoute)
                continue
              }
              let area = row.administration.gel?.areaCm2?.scalar ?? g.referenceAreaCm2
              let half = 0.008 * g.strengthMgPerGram.scalar
              let density = min(
                2,
                max(
                  0.5,
                  (1 + g.referenceDoseMg / g.referenceAreaCm2 / half) / (1 + mass / area / half)))
              gel = .init(
                product: g, area: area,
                penetration: g.penetrationRate * (site == .abdomen ? 1.1 : 1) * density
                  * (adj?.gelPenetrationMultiplier ?? 1),
                loss: g.surfaceLossRate * (adj?.gelSurfaceLossMultiplier ?? 1),
                release: g.reservoirReleaseRate * (adj?.absorptionRateMultiplier ?? 1),
                wash: row.administration.gel?.washAfterHours?.scalar)
              if row.administration.gel?.areaCm2 == nil { warn(.defaultGelAreaUsed) }
              warn(.uncertainLayeredGelExposure)
            } else if row.administration.gel?.washAfterHours != nil {
              gap(.unsupportedGelApplication)
              continue
            }
          }
          if row.route == .sublingual {
            let inputs = row.estimationInputs.filter {
              $0.algorithmId == r.model.rawValue && $0.name == "FastFraction"
            }
            if let input = inputs.first {
              guard inputs.count == 1, input.unit == nil || input.unit == "1",
                (0...1).contains(input.value), p.slowRate > 0
              else { throw HRTError.invalidRequest }
              p.fastFraction = input.value.scalar
            } else if adj?.fastFraction == nil {
              guard let minutes = row.administration.sublingual?.durationMinutes, minutes > 0 else {
                gap(.missingSublingualDuration)
                continue
              }
              let tiers =
                set.info.id == "HRTDB" && key == "E2"
                ? ParameterCatalog.availableSets.first { $0.info.id == "Kira" }?.sublingual
                : set.sublingual
              if let t = tiers {
                p.fastFraction = t.fraction(at: minutes)
              }
            }
            warn(.uncertainSublingualExposure)
          } else if r.model == .singleDepot, p.route.depot, p.fastFraction < 1 {
            let f = p.fastFraction
            p.fastRate = 1 / ((f == 0 ? 0 : f / p.fastRate) + (1 - f) / p.slowRate)
            p.fastFraction = 1
            p.slowRate = 0
            p.slowExposure = 0
          }
          if key == "EU", row.route == .intramuscularInjection { warn(.experimentalDepotPrior) }
        }
        result.appliedParameters.append(
          .init(
            logId: row.id, at: at, parameters: p, amount: mass, wearHours: wear,
            wearCutoff: wearCutoff,
            implantInputMgPerHour: implantInput, implantReleaseHours: implantReleaseHours,
            gel: gel,
            adjustment: adj, topicalExposure: topicalExposure))
      }
    }
    try result.calibrate(labReports)
    return result
  }
}
