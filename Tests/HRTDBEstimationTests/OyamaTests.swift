import Foundation
import HRTDBDomain
import HRTDBEstimation
import Testing

struct OyamaTests {
  let profile = UUID()
  let start: Instant

  init() throws {
    start = try Instant("2026-01-01T09:00:00Z")
  }

  private func request(_ hormone: HRTDBDomain.Hormone) throws -> EstimationRequest {
    try EstimationRequest(
      profileId: profile, hormone: hormone, asOf: Instant("2026-01-29T09:00:00Z"),
      bodyWeightKg: 70, model: .dualDepot, calibration: .none)
  }

  private func dose(_ code: String, _ mass: Decimal) throws -> MedicationLog {
    var log = try MedicationLog(
      createdAt: start, updatedAt: start, profileId: profile, date: LocalDate("2026-01-01"),
      time: LocalTime("09:00:00.0000000"), route: .oral)
    try log.captureDirectDose([.init(name: code, code: code, massMg: mass)])
    return log
  }

  @Test(arguments: [
    (HRTDBDomain.Hormone.cyproteroneAcetate, "CPA", 100, "2026-01-01T12:00:00Z", 284.9988856537512),
    (.cyproteroneAcetate, "CPA", 100, "2026-01-04T09:00:00Z", 21.396698149005772),
    (.bicalutamide, "BICA", 50, "2026-01-02T16:00:00Z", 266.71629422188744),
    (.bicalutamide, "BICAL", 50, "2026-01-04T09:00:00Z", 228.35572764619926),
  ])
  func oralReference(
    hormone: HRTDBDomain.Hormone, code: String, mass: Int, timestamp: String, expected: Double
  ) throws {
    var r = try request(hormone)
    r.parameterSetId = "Oyama"
    let logs = try [dose(code, Decimal(mass)), dose("EV", 2)]
    let result = try HormoneEstimator.run(r, medicationLogs: logs)
    #expect(result.unit == .ngPerMl)
    #expect(result.doseDiagnostics.isEmpty)
    #expect(result.appliedParameters.count == 1)
    #expect(result.at(start).exogenous == 0)
    let estimate = try #require(result.at(Instant(timestamp)).total)
    #expect(abs(estimate - expected) < 1e-8)
    #expect(throws: HRTError.invalidRequest) { try result.freeTestosterone(at: start) }
    r.parameterSetId = "Recorder"
    #expect(throws: HRTError.invalidRequest) { try HormoneEstimator.run(r, medicationLogs: logs) }
    r.parameterSetId = "Oyama"
    r.calibration = .amplitude
    r.baseline = 0
    r.labMarkerId = UUID()
    #expect(throws: HRTError.invalidRequest) { try HormoneEstimator.run(r, medicationLogs: logs) }
  }

  @Test func mixedAndRepeatedDoses() throws {
    var mixed = try dose("CPA", 1)
    try mixed.captureDirectDose([
      .init(name: "EV", code: "EV", massMg: 2), .init(name: "CPA", code: "CPA", massMg: 1),
    ])
    let estradiol = try HormoneEstimator.run(request(.estradiol), medicationLogs: [mixed])
    #expect(estradiol.appliedParameters.map { $0.parameters.compoundCode } == ["EV"])
    #expect(estradiol.doseDiagnostics.isEmpty)
    var unsupported = try dose("CPA", 1)
    unsupported.route = .sublingual
    unsupported.time = try LocalTime("13:00:00.0000000")
    let result = try HormoneEstimator.run(
      request(.cyproteroneAcetate),
      medicationLogs: [mixed, dose("CPA", 1), dose("BICA", 50), unsupported])
    let peak = try #require(result.at(Instant("2026-01-01T12:00:00Z")).total)
    #expect(abs(peak - 5.699977713075024) < 1e-8)
    #expect(try result.at(Instant("2026-01-01T14:00:00Z")).total == nil)
    #expect(result.doseDiagnostics.map(\.issue) == [.unsupportedPreparationOrRoute])
  }

  @Test func freeTestosterone() throws {
    var r = try request(.testosterone)
    let missing = try HormoneEstimator.run(r, medicationLogs: [])
    #expect(try missing.freeTestosterone(at: start) == nil)
    r.baseline = 500
    let result = try HormoneEstimator.run(r, medicationLogs: [])
    let free = try #require(try result.freeTestosterone(at: start))
    #expect(abs(free - 10.85157189862764) < 1e-9)
    var gap = try dose("T", 1)
    gap.isDoseUnknown = true
    let partial = try HormoneEstimator.run(r, medicationLogs: [gap])
    #expect(try partial.freeTestosterone(at: start) == nil)
    let adjusted = try EstimationResult.freeTestosterone(
      totalNgPerDl: 500, shbgNmolPerL: 45, albuminGPerDl: 4)
    #expect(abs(adjusted - 8.743516297038306) < 1e-9)
    #expect(try EstimationResult.freeTestosterone(totalNgPerDl: 0) == 0)
    #expect(throws: HRTError.invalidRequest) {
      try EstimationResult.freeTestosterone(totalNgPerDl: 500, shbgNmolPerL: -1)
    }
    #expect(throws: HRTError.invalidRequest) {
      try EstimationResult.freeTestosterone(totalNgPerDl: .nan)
    }
  }
}
