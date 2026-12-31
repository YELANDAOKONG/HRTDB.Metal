import Foundation
import HRTDBDomain
import HRTDBEstimation
import Testing

// Synthetic inputs and outputs captured at the public .NET estimator boundary.
private struct Vector: Decodable, Sendable {
  struct Input: Decodable, Sendable {
    let name: String, request: Request, logs: [MedicationLog], reports: [LabReport]
  }
  struct Request: Decodable, Sendable {
    let profileId: UUID, target: HRTDBEstimation.EstimationTarget, asOf: Instant,
      bodyWeightKg: Double,
      model: EstimationModel, calibration: CalibrationMethod, labMarkerId: UUID?, baseline: Double?,
      parameterSetId: String, routeAdjustments: [Adjustment], calibrationOptions: Options
    let limitOpenPatchWearToCutoff: Bool?
    var value: EstimationRequest {
      var r = EstimationRequest(
        profileId: profileId, target: target, asOf: asOf, bodyWeightKg: bodyWeightKg,
        model: model, calibration: calibration, labMarkerId: labMarkerId, baseline: baseline,
        parameterSetId: parameterSetId)
      r.routeAdjustments = routeAdjustments.map(\.value)
      r.calibrationOptions = calibrationOptions.value
      r.limitOpenPatchWearToCutoff = limitOpenPatchWearToCutoff ?? false
      return r
    }
    enum CodingKeys: String, CodingKey {
      case profileId = "ProfileId"
      case target = "Target"
      case asOf = "AsOf"
      case bodyWeightKg = "BodyWeightKg"
      case model = "Model"
      case calibration = "Calibration"
      case labMarkerId = "LabMarkerId"
      case baseline = "Baseline"
      case parameterSetId = "ParameterSetId"
      case routeAdjustments = "RouteAdjustments"
      case calibrationOptions = "CalibrationOptions"
      case limitOpenPatchWearToCutoff = "LimitOpenPatchWearToCutoff"
    }
  }
  struct Options: Decodable, Sendable {
    let maximumAmplitudeFold: Double, maximumAbsorptionFold: Double, logResidualScale: Double,
      minimumDrugContribution: Double?, sampleClusterWidth: String, minimumAbsorptionClusters: Int
    var value: CalibrationOptions {
      var o = CalibrationOptions()
      o.maximumAmplitudeFold = maximumAmplitudeFold
      o.maximumAbsorptionFold = maximumAbsorptionFold
      o.logResidualScale = logResidualScale
      o.minimumDrugContribution = minimumDrugContribution
      o.minimumAbsorptionClusters = minimumAbsorptionClusters
      o.sampleClusterHours = Double(sampleClusterWidth.prefix(2))!
      return o
    }
    enum CodingKeys: String, CodingKey {
      case maximumAmplitudeFold = "MaximumAmplitudeFold"
      case maximumAbsorptionFold = "MaximumAbsorptionFold"
      case logResidualScale = "LogResidualScale"
      case minimumDrugContribution = "MinimumDrugContribution"
      case sampleClusterWidth = "SampleClusterWidth"
      case minimumAbsorptionClusters = "MinimumAbsorptionClusters"
    }
  }
  struct Adjustment: Decodable, Sendable {
    let compoundCode: String, route: RouteOfAdministration, source: String,
      absorptionRateMultiplier: Double, hydrolysisRateMultiplier: Double,
      eliminationRateMultiplier: Double, exposureMultiplier: Double, fastFraction: Double?,
      gelPenetrationMultiplier: Double, gelSurfaceLossMultiplier: Double
    var value: RouteAdjustment {
      var a = RouteAdjustment(compoundCode: compoundCode, route: route, source: source)
      a.absorptionRateMultiplier = absorptionRateMultiplier
      a.hydrolysisRateMultiplier = hydrolysisRateMultiplier
      a.eliminationRateMultiplier = eliminationRateMultiplier
      a.exposureMultiplier = exposureMultiplier
      a.fastFraction = fastFraction
      a.gelPenetrationMultiplier = gelPenetrationMultiplier
      a.gelSurfaceLossMultiplier = gelSurfaceLossMultiplier
      return a
    }
    enum CodingKeys: String, CodingKey {
      case compoundCode = "CompoundCode"
      case route = "Route"
      case source = "Source"
      case absorptionRateMultiplier = "AbsorptionRateMultiplier"
      case hydrolysisRateMultiplier = "HydrolysisRateMultiplier"
      case eliminationRateMultiplier = "EliminationRateMultiplier"
      case exposureMultiplier = "ExposureMultiplier"
      case fastFraction = "FastFraction"
      case gelPenetrationMultiplier = "GelPenetrationMultiplier"
      case gelSurfaceLossMultiplier = "GelSurfaceLossMultiplier"
    }
  }
  struct Output: Decodable, Sendable {
    let points: [Point], calibrationStatus: HRTDBEstimation.CalibrationStatus, amplitude: Double,
      depotAbsorption: Double, independentSampleClusters: Int,
      absorptionEvidence: AbsorptionDiagnostic, amplitudeAtBound: Bool, doseDiagnostics: [Dose],
      labDiagnostics: [Lab]
    let appliedImplants: [Implant]?
    enum CodingKeys: String, CodingKey {
      case points
      case calibrationStatus = "CalibrationStatus"
      case amplitude = "Amplitude"
      case depotAbsorption = "DepotAbsorption"
      case independentSampleClusters = "IndependentSampleClusters"
      case absorptionEvidence = "AbsorptionEvidence"
      case amplitudeAtBound = "AmplitudeAtBound"
      case doseDiagnostics = "DoseDiagnostics"
      case labDiagnostics = "LabDiagnostics"
      case appliedImplants
    }
  }
  struct Implant: Decodable, Sendable {
    let logId: UUID, activeMassMg: Double, implantInputMgPerHour: Double,
      implantReleaseHours: Double,
      defaultImplantReleaseHours: Double
    enum CodingKeys: String, CodingKey {
      case logId = "LogId"
      case activeMassMg = "ActiveMassMg"
      case implantInputMgPerHour = "ImplantInputMgPerHour"
      case implantReleaseHours = "ImplantReleaseHours"
      case defaultImplantReleaseHours = "DefaultImplantReleaseHours"
    }
  }
  struct Point: Decodable, Sendable {
    let at: Instant, exogenous: Double, total: Double?, hasIncompleteHistory: Bool,
      usesPlannedWear: Bool
    enum CodingKeys: String, CodingKey {
      case at = "At"
      case exogenous = "Exogenous"
      case total = "Total"
      case hasIncompleteHistory = "HasIncompleteHistory"
      case usesPlannedWear = "UsesPlannedWear"
    }
  }
  struct Dose: Decodable, Sendable {
    let logId: UUID, issue: DoseIssue, compoundCode: String?
    enum CodingKeys: String, CodingKey {
      case logId = "LogId"
      case issue = "Issue"
      case compoundCode = "CompoundCode"
    }
  }
  struct Lab: Decodable, Sendable {
    let itemId: UUID, disposition: LabDisposition, observed: Double?, predicted: Double?,
      residual: Double?
    enum CodingKeys: String, CodingKey {
      case itemId = "ItemId"
      case disposition = "Disposition"
      case observed = "Observed"
      case predicted = "Predicted"
      case residual = "Residual"
    }
  }
  let input: Input, output: Output?
  static let cases: Result<[Vector], any Error> = Result {
    try ["Cases", "Patches", "NasalAndImplants"].flatMap { resource in
      let url = try #require(Bundle.module.url(forResource: resource, withExtension: "json"))
      return try JSONDecoder().decode([Vector].self, from: Data(contentsOf: url))
    }
  }
}
private func close(_ x: Double?, _ y: Double?) -> Bool {
  guard let x, let y else { return x == y }
  return abs(x - y) < 1e-6 * max(1, abs(y))
}
struct EstimationTests {
  @Test(arguments: ["E2", "T"])
  func patchInputUnitsAndAdjustments(_ code: String) throws {
    let cases = try Vector.cases.get()
    func applied(_ mode: String) throws -> AppliedDoseParameters {
      let name = "Patch_\(code)_HRTDB_\(mode)"
      let input = try #require(cases.first { $0.input.name == name }?.input)
      var request = input.request.value
      var adjustment = RouteAdjustment(
        compoundCode: code, route: .transdermalPatch, source: "Synthetic")
      adjustment.absorptionRateMultiplier = 2
      request.routeAdjustments = [adjustment]
      let result = try HormoneEstimator.run(request, medicationLogs: input.logs)
      #expect(result.modelVersion == "1.7.0")
      return try #require(result.appliedParameters.first)
    }
    let load = try applied("Load")
    #expect(load.activeMassMg == (code == "E2" ? 0.72 : 10))
    #expect(load.patchInputMgPerHour == nil)
    #expect(load.parameters.fastRate == (code == "E2" ? 0.007 : 0.0192))
    #expect(load.wearHours == 24)
    let rate = try applied("Rate")
    #expect(rate.activeMassMg == nil)
    #expect(rate.patchInputMgPerHour == 50.0 / 24000)
    #expect(rate.parameters.fastRate == 0)
    #expect(rate.wearHours == nil)
    if code == "T" {
      let branded = try applied("Androderm")
      #expect(branded.parameters.fastExposure == 3.5078419552373226)
      #expect(branded.parameters.fastRate == 0)
    }
  }

  @Test func enginePassesThePatchCutoffOption() throws {
    let input = try #require(
      Vector.cases.get().first { $0.input.name == "Patch_E2_HRTDB_Rate_Limited" }?.input)
    let request = input.request.value
    let preference = EstimationPreference(
      profileId: request.profileId, targetId: request.target.rawValue,
      algorithmId: request.model.rawValue, parameterSetId: request.parameterSetId,
      calibrationMethodId: request.calibration.rawValue,
      settings: [.init(name: "Baseline", decimalValue: 10)])
    let afterCutoff = try Instant("2026-01-03T11:00:00Z")
    let expected = try HormoneEstimator.run(request, medicationLogs: input.logs).at(afterCutoff)
    let result = try HormoneEstimator.engine.run(
      preference,
      input: .init(
        asOf: request.asOf, bodyWeightKg: request.bodyWeightKg, medicationLogs: input.logs,
        limitOpenPatchWearToCutoff: true))
    #expect(result.at(afterCutoff).hasIncompleteHistory)
    #expect(result.at(afterCutoff).total == nil)
    #expect(close(result.at(afterCutoff).exogenous, expected.exogenous))
  }

  @Test(arguments: 0..<184) func reference(_ index: Int) throws {
    let cases = try Vector.cases.get()
    try #require(cases.count == 184)
    let v = cases[index]
    let input = v.input
    let name = Comment(rawValue: input.name)
    func run() throws -> EstimationResult {
      try HormoneEstimator.run(
        input.request.value, medicationLogs: input.logs, labReports: input.reports)
    }
    guard let expected = v.output else {
      #expect(throws: HRTError.invalidRequest, name) { try run() }
      return
    }
    let actual = try run()
    #expect(actual.calibrationStatus == expected.calibrationStatus, name)
    #expect(actual.absorptionEvidence == expected.absorptionEvidence, name)
    #expect(actual.independentSampleClusters == expected.independentSampleClusters, name)
    #expect(actual.amplitudeAtBound == expected.amplitudeAtBound, name)
    #expect(close(actual.amplitude, expected.amplitude), name)
    #expect(close(actual.depotAbsorption, expected.depotAbsorption), name)
    #expect(actual.doseDiagnostics.map(\.issue) == expected.doseDiagnostics.map(\.issue), name)
    #expect(actual.doseDiagnostics.map(\.logId) == expected.doseDiagnostics.map(\.logId), name)
    #expect(
      actual.doseDiagnostics.map(\.code) == expected.doseDiagnostics.map(\.compoundCode), name)
    #expect(
      actual.labDiagnostics.map(\.disposition) == expected.labDiagnostics.map(\.disposition), name)
    if let implants = expected.appliedImplants {
      let applied = actual.appliedParameters.filter { $0.parameters.route == .implant }
      #expect(applied.map(\.logId) == implants.map(\.logId), name)
      for implant in implants {
        let dose = try #require(applied.first { $0.logId == implant.logId }, name)
        #expect(close(dose.activeMassMg, implant.activeMassMg), name)
        #expect(close(dose.implantInputMgPerHour, implant.implantInputMgPerHour), name)
        #expect(close(dose.implantReleaseHours, implant.implantReleaseHours), name)
        #expect(
          close(dose.parameters.defaultImplantReleaseHours, implant.defaultImplantReleaseHours),
          name)
        #expect(dose.patchInputMgPerHour == nil && dose.wearHours == nil, name)
      }
    }
    for l in expected.labDiagnostics {
      let d = try #require(actual.labDiagnostics.first { $0.itemId == l.itemId }, name)
      #expect(close(d.observed, l.observed), name)
      #expect(close(d.predicted, l.predicted), name)
      #expect(close(d.residual, l.residual), name)
    }
    for p in expected.points {
      let x = actual.at(p.at)
      #expect(close(x.exogenous, p.exogenous), name)
      #expect(close(x.total, p.total), name)
      #expect(x.hasIncompleteHistory == p.hasIncompleteHistory, name)
      #expect(x.usesPlannedWear == p.usesPlannedWear, name)
    }
  }
}

// .NET 227d4db, reusing the T and E2 histories from Cases.json.
private struct CalibrationReference: Decodable {
  struct Estimate: Decodable {
    let parameter: String, multiplier: Double, lower: Double?, upper: Double?
  }
  struct Summary: Decodable {
    let estimates: [Estimate], effectiveSamples: Double?, acceptanceRate: Double?
    let maximumRHat: Double?, driftPerYear: Double?, converged: Bool?
  }
  let index: Int, method: CalibrationMethod, parameters: FitParameters, history: CalibrationHistory
  let calibrationStatus: CalibrationStatus, calibration: Summary
  let amplitude: Double, depotAbsorption: Double, time: Instant, laterAt: Instant, first: Double,
    later: Double
}

extension EstimationTests {
  @Test func calibrationParity() throws {
    let url = try #require(
      Bundle.module.url(forResource: "CalibrationParity", withExtension: "json"))
    let cases = try JSONDecoder().decode([CalibrationReference].self, from: Data(contentsOf: url))
    #expect(cases.count == 14)
    for v in cases {
      let input = try Vector.cases.get()[v.index].input
      var request = input.request.value
      request.calibration = v.method
      request.calibrationOptions.parameters = v.parameters
      request.calibrationOptions.history = v.history
      let actual = try HormoneEstimator.run(
        request, medicationLogs: input.logs, labReports: input.reports)
      let label = Comment(rawValue: "\(v.method) case \(v.index)")
      #expect(actual.calibrationStatus == v.calibrationStatus, label)
      #expect(close(actual.amplitude, v.amplitude), label)
      #expect(close(actual.depotAbsorption, v.depotAbsorption), label)
      #expect(close(actual.at(v.time).exogenous, v.first), label)
      #expect(close(actual.at(v.laterAt).exogenous, v.later), label)
      let summary = actual.calibration
      #expect(summary.converged == v.calibration.converged, label)
      #expect(close(summary.effectiveSamples, v.calibration.effectiveSamples), label)
      #expect(close(summary.maximumRHat, v.calibration.maximumRHat), label)
      #expect(close(summary.acceptanceRate, v.calibration.acceptanceRate), label)
      #expect(close(summary.driftPerYear, v.calibration.driftPerYear), label)
      #expect(summary.estimates.count == v.calibration.estimates.count, label)
      for (x, y) in zip(summary.estimates, v.calibration.estimates) {
        #expect(x.parameter == y.parameter, label)
        #expect(close(x.multiplier, y.multiplier), label)
        #expect(close(x.lower, y.lower), label)
        #expect(close(x.upper, y.upper), label)
      }
    }
  }
}

extension EstimationTests {
  @Test func portableCalibrationAndPairedInteraction() throws {
    let input = try Vector.cases.get()[102].input
    var request = input.request.value
    let preference = EstimationPreference(
      profileId: request.profileId, targetId: "Estradiol", algorithmId: "DualDepot",
      parameterSetId: "HRTDB",
      markerId: request.labMarkerId, calibrationMethodId: "Mipd",
      settings: [
        .init(name: "Baseline", decimalValue: 20, unit: "pg/mL"),
        .init(name: "Parameters", textValue: "AmplitudeClearance"),
        .init(name: "Mipd.Iterations", decimalValue: 40),
        .init(name: "CpaInteraction.ApplyEstradiolAmplitudeToCpa", booleanValue: true),
        .init(name: "CpaInteraction.ApplyCpaInhibitionToEstradiol", booleanValue: true),
        .init(name: "CpaInteraction.HalfMaxNgPerMl", decimalValue: 25, unit: "ng/mL"),
      ])
    let e2 = try HormoneEstimator.engine.run(
      preference,
      input: .init(
        asOf: request.asOf, bodyWeightKg: 70, medicationLogs: input.logs, labReports: input.reports)
    )
    #expect(e2.request.calibrationOptions.mipd.iterations == 40)
    #expect(e2.calibration.estimates.count == 2)
    let start = try Instant("2026-01-01T09:00:00Z")
    var dose = try MedicationLog(
      createdAt: start, updatedAt: start, profileId: request.profileId,
      date: LocalDate("2026-01-01"), time: LocalTime("09:00:00.0000000"), route: .oral)
    try dose.captureDirectDose([.init(name: "CPA", code: "CPA", massMg: 10)])
    request.target = .cyproteroneAcetate
    request.labMarkerId = nil
    request.calibration = .none
    request.baseline = nil
    let cpa = try HormoneEstimator.run(request, medicationLogs: [dose])
    let time = try Instant("2026-01-01T13:00:00Z")
    let pair = try e2.withCpa(cpa, at: time)
    let adjusted = cpa.at(time).exogenous * e2.amplitude
    #expect(adjusted > 0)
    #expect(close(pair.cpa.total, adjusted))
    #expect(
      close(
        pair.estradiol.total, 20 + e2.at(time).exogenous / (1 - 0.2 * adjusted / (25 + adjusted))))
    let off = try e2.withCpa(cpa, at: time, options: .init())
    #expect(off.estradiol.total == e2.at(time).total)
  }

  @Test func mixedRoutesAndEvidencePolicy() throws {
    let input = try Vector.cases.get()[102].input
    var request = input.request.value
    request.calibration = .mipd
    request.calibrationOptions.routes = .isolated
    request.calibrationOptions.isolationFraction = 1
    let start = try Instant("2026-01-01T09:00:00Z")
    var dose = try MedicationLog(
      createdAt: start, updatedAt: start, profileId: request.profileId,
      date: LocalDate("2026-01-01"), time: LocalTime("09:00:00.0000000"), route: .oral)
    try dose.captureDirectDose([.init(name: "E2", code: "E2", massMg: 2)])
    let logs = input.logs + [dose]
    let isolated = try HormoneEstimator.run(
      request, medicationLogs: logs, labReports: input.reports)
    #expect(isolated.labDiagnostics.first?.disposition == .mixedRouteExposure)
    request.calibrationOptions.routes = .independent
    let joint = try HormoneEstimator.run(request, medicationLogs: logs, labReports: input.reports)
    #expect(joint.calibration.estimates.count == 2)
    #expect(joint.calibration.estimates.contains { $0.route == .oral })
    request.calibrationOptions.fallback = .reject
    #expect(throws: HRTError.invalidRequest) {
      try HormoneEstimator.run(request, medicationLogs: logs)
    }
    request.calibration = .mcmc
    request.calibrationOptions.mcmc.maxEvaluations = 128
    #expect(throws: HRTError.invalidRequest) {
      try HormoneEstimator.run(request, medicationLogs: logs, labReports: input.reports)
    }
  }
}

extension EstimationTests {
  @Test func missingReportTimeUsesCreationForAvailability() throws {
    let input = try Vector.cases.get()[103].input
    var report = input.reports[2]
    report.reportTime = nil
    var request = input.request.value
    let result = try HormoneEstimator.run(request, medicationLogs: input.logs, labReports: [report])
    let lab = try #require(result.labDiagnostics.first)
    #expect(lab.disposition == .used)
    #expect(lab.availableAt == report.createdAt)
    #expect(close(lab.predicted, 200))
    request.calibrationOptions.history = .forward
    let forward = try HormoneEstimator.run(request, medicationLogs: input.logs, labReports: [report])
    let collected = try #require(lab.collectedAt)
    #expect(!close(forward.at(collected).total, 200))
    #expect(close(forward.at(report.createdAt).total, result.at(report.createdAt).total))
  }
}
