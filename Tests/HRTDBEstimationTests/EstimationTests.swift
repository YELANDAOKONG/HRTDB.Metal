import Foundation
import HRTDBDomain
import HRTDBEstimation
import Testing

// Inputs and outputs captured at the public .NET estimator boundary while
// running every original EstimationTests method with all its InlineData.
private struct Vector: Decodable, Sendable {
  struct Input: Decodable, Sendable {
    let name: String, request: Request, logs: [MedicationLog], reports: [LabReport]
  }
  struct Request: Decodable, Sendable {
    let ProfileId: UUID, Hormone: HRTDBDomain.Hormone, AsOf: Instant, BodyWeightKg: Double,
      Model: EstimationModel, Calibration: CalibrationMethod, LabMarkerId: UUID?, Baseline: Double?,
      ParameterSetId: String, RouteAdjustments: [Adjustment], CalibrationOptions: Options
    var value: EstimationRequest {
      var r = EstimationRequest(
        profileId: ProfileId, hormone: Hormone, asOf: AsOf, bodyWeightKg: BodyWeightKg,
        model: Model, calibration: Calibration, labMarkerId: LabMarkerId, baseline: Baseline,
        parameterSetId: ParameterSetId)
      r.routeAdjustments = RouteAdjustments.map(\.value)
      r.calibrationOptions = CalibrationOptions.value
      return r
    }
  }
  struct Options: Decodable, Sendable {
    let MaximumAmplitudeFold: Double, MaximumAbsorptionFold: Double, LogResidualScale: Double,
      MinimumDrugContribution: Double?, SampleClusterWidth: String, MinimumAbsorptionClusters: Int
    var value: CalibrationOptions {
      var o = CalibrationOptions()
      o.maximumAmplitudeFold = MaximumAmplitudeFold
      o.maximumAbsorptionFold = MaximumAbsorptionFold
      o.logResidualScale = LogResidualScale
      o.minimumDrugContribution = MinimumDrugContribution
      o.minimumAbsorptionClusters = MinimumAbsorptionClusters
      o.sampleClusterHours = Double(SampleClusterWidth.prefix(2))!
      return o
    }
  }
  struct Adjustment: Decodable, Sendable {
    let CompoundCode: String, Route: RouteOfAdministration, Source: String,
      AbsorptionRateMultiplier: Double, HydrolysisRateMultiplier: Double,
      EliminationRateMultiplier: Double, ExposureMultiplier: Double, FastFraction: Double?,
      GelPenetrationMultiplier: Double, GelSurfaceLossMultiplier: Double
    var value: RouteAdjustment {
      var a = RouteAdjustment(compoundCode: CompoundCode, route: Route, source: Source)
      a.absorptionRateMultiplier = AbsorptionRateMultiplier
      a.hydrolysisRateMultiplier = HydrolysisRateMultiplier
      a.eliminationRateMultiplier = EliminationRateMultiplier
      a.exposureMultiplier = ExposureMultiplier
      a.fastFraction = FastFraction
      a.gelPenetrationMultiplier = GelPenetrationMultiplier
      a.gelSurfaceLossMultiplier = GelSurfaceLossMultiplier
      return a
    }
  }
  struct Output: Decodable, Sendable {
    let points: [Point], CalibrationStatus: HRTDBEstimation.CalibrationStatus, Amplitude: Double,
      DepotAbsorption: Double, IndependentSampleClusters: Int,
      AbsorptionEvidence: AbsorptionDiagnostic, AmplitudeAtBound: Bool, DoseDiagnostics: [Dose],
      LabDiagnostics: [Lab]
  }
  struct Point: Decodable, Sendable {
    let At: Instant, Exogenous: Double, Total: Double?, HasIncompleteHistory: Bool,
      UsesPlannedWear: Bool
  }
  struct Dose: Decodable, Sendable { let LogId: UUID, Issue: DoseIssue, CompoundCode: String? }
  struct Lab: Decodable, Sendable {
    let ItemId: UUID, Disposition: LabDisposition, Observed: Double?, Predicted: Double?,
      Residual: Double?
  }
  let input: Input, output: Output?
  static let cases: Result<[Vector], any Error> = Result {
    let url = try #require(Bundle.module.url(forResource: "Cases", withExtension: "json"))
    return try JSONDecoder().decode([Vector].self, from: Data(contentsOf: url))
  }
}
private func close(_ x: Double?, _ y: Double?) -> Bool {
  guard let x, let y else { return x == y }
  return abs(x - y) < 1e-6 * max(1, abs(y))
}
struct EstimationTests {
  @Test(arguments: 0..<104) func reference(_ index: Int) throws {
    let cases = try Vector.cases.get()
    try #require(cases.count == 104)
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
    #expect(actual.calibrationStatus == expected.CalibrationStatus, name)
    #expect(actual.absorptionEvidence == expected.AbsorptionEvidence, name)
    #expect(actual.independentSampleClusters == expected.IndependentSampleClusters, name)
    #expect(actual.amplitudeAtBound == expected.AmplitudeAtBound, name)
    #expect(close(actual.amplitude, expected.Amplitude), name)
    #expect(close(actual.depotAbsorption, expected.DepotAbsorption), name)
    #expect(actual.doseDiagnostics.map(\.issue) == expected.DoseDiagnostics.map(\.Issue), name)
    #expect(actual.doseDiagnostics.map(\.logId) == expected.DoseDiagnostics.map(\.LogId), name)
    #expect(
      actual.doseDiagnostics.map(\.code) == expected.DoseDiagnostics.map(\.CompoundCode), name)
    #expect(
      actual.labDiagnostics.map(\.disposition) == expected.LabDiagnostics.map(\.Disposition), name)
    for l in expected.LabDiagnostics {
      let d = try #require(actual.labDiagnostics.first { $0.itemId == l.ItemId }, name)
      #expect(close(d.observed, l.Observed), name)
      #expect(close(d.predicted, l.Predicted), name)
      #expect(close(d.residual, l.Residual), name)
    }
    for p in expected.points {
      let x = actual.at(p.At)
      #expect(close(x.exogenous, p.Exogenous), name)
      #expect(close(x.total, p.Total), name)
      #expect(x.hasIncompleteHistory == p.HasIncompleteHistory, name)
      #expect(x.usesPlannedWear == p.UsesPlannedWear, name)
    }
  }
}
