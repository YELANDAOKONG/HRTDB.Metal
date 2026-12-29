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

  @Test func savedOverridesReplaceGeneralAdjustment() throws {
    let product = Medication(
      profileId: profile, genericName: "CPA", substanceCode: "CPA", category: .antiandrogen)
    let direct = try dose("CPA", 100)
    var log = MedicationLog(
      createdAt: start, updatedAt: start, profileId: profile, medicationId: product.id,
      date: direct.date, time: direct.time, dose: 100, doseUnit: .mg, route: .oral)
    try log.captureDose(product)
    var model = PersonalPkModel(
      profileId: profile, targetId: "CyproteroneAcetate", algorithmId: "DualDepot",
      parameterSetId: "Oyama", modelName: "Test", modelVersion: "1")
    model.parameters = [.init(modelId: model.id, name: "ExposureMultiplier", value: 99, unit: "1")]
    model.routeAdjustments = [
      .init(
        modelId: model.id, compoundCode: "CPA", route: .oral, source: "General",
        settings: [.init(name: "ExposureMultiplier", decimalValue: 2)]),
      .init(
        modelId: model.id, compoundCode: "CPA", route: .oral, medicationId: product.id,
        source: "Product", settings: [.init(name: "ExposureMultiplier", decimalValue: 3)]),
    ]
    let preference = EstimationPreference(
      profileId: profile, targetId: model.targetId, algorithmId: model.algorithmId,
      parameterSetId: model.parameterSetId, personalPkModelId: model.id, calibrationMethodId: "None"
    )
    let time = try Instant("2026-01-01T12:00:00Z")
    let input = ConcentrationInput(asOf: time, bodyWeightKg: 70, medicationLogs: [direct, log])
    let result = try HormoneEstimator.engine.run(preference, model: model, input: input)
    #expect(abs(result.at(time).exogenous - 5 * 284.9988856537512) < 1e-8)
    model.routeAdjustments[0].settings[0].decimalValue = -1
    #expect(throws: HRTError.invalidRequest) {
      try HormoneEstimator.engine.run(preference, model: model, input: input)
    }
  }

  @Test func externalAlgorithmAndTypedSettings() throws {
    var p = EstimationPreference(
      profileId: profile, targetId: "External", algorithmId: "Scale",
      parameterSetId: "Example", calibrationMethodId: "Custom",
      settings: [.init(name: "Factor", decimalValue: 2)])
    let engine = EstimationEngine<Decimal, Decimal>(algorithms: [
      "Scale": { preference, _, input in
        guard let factor = preference.settings.first?.decimalValue else {
          throw HRTError.invalidRequest
        }
        return input * factor
      }
    ])
    #expect(try engine.run(p, input: 3) == 6)
    let input = ConcentrationInput(asOf: start, bodyWeightKg: 70, medicationLogs: [])
    #expect(throws: HRTError.invalidRequest) { try HormoneEstimator.engine.run(p, input: input) }
    p = .init(
      profileId: profile, targetId: "Testosterone", algorithmId: "DualDepot",
      parameterSetId: "Oyama",
      calibrationMethodId: "None",
      settings: [
        .init(name: "Baseline", decimalValue: 500, unit: "ng/dL"),
        .init(name: "Shbg", decimalValue: 40, unit: "nmol/L"),
        .init(name: "Albumin", decimalValue: 4),
      ])
    let result = try HormoneEstimator.engine.run(p, input: input)
    #expect(
      try result.freeTestosterone(at: start)
        == EstimationResult.freeTestosterone(totalNgPerDl: 500, shbgNmolPerL: 40, albuminGPerDl: 4))
    for bad in [
      EstimationSetting(name: "Baseline", decimalValue: 1, unit: "ng/mL"),
      .init(name: "Unknown", decimalValue: 1),
      .init(name: "Baseline", textValue: "1"),
      .init(name: "MinimumAbsorptionClusters", decimalValue: 3.5),
    ] {
      p.settings = [bad]
      #expect(throws: HRTError.invalidRequest) { try HormoneEstimator.engine.run(p, input: input) }
    }
  }

  private func request(_ target: HRTDBEstimation.EstimationTarget) throws -> EstimationRequest {
    try EstimationRequest(
      profileId: profile, target: target, asOf: Instant("2026-01-29T09:00:00Z"),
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
    (
      HRTDBEstimation.EstimationTarget.cyproteroneAcetate, "CPA", 100, "2026-01-01T12:00:00Z",
      284.9988856537512
    ),
    (.cyproteroneAcetate, "CPA", 100, "2026-01-04T09:00:00Z", 21.396698149005772),
    (.bicalutamide, "BICA", 50, "2026-01-02T16:00:00Z", 266.71629422188744),
    (.bicalutamide, "BICAL", 50, "2026-01-04T09:00:00Z", 228.35572764619926),
  ])
  func oralReference(
    target: HRTDBEstimation.EstimationTarget, code: String, mass: Int, timestamp: String,
    expected: Double
  ) throws {
    var r = try request(target)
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

  // Reference values from Oyama runSimulation and the Transmtf/Kira pk.ts kernels.
  @Test(arguments: ["HRTDB", "Oyama", "Transmtf", "Kira"])
  func oralModels(_ set: String) throws {
    func estimate(
      _ target: HRTDBEstimation.EstimationTarget, _ code: String, _ mass: Decimal, days: Int,
      at timestamp: String, kg: Double = 70
    ) throws -> Double {
      var r = try request(target)
      r.parameterSetId = set
      r.bodyWeightKg = kg
      r.asOf = try Instant("2026-03-02T09:00:00Z")
      let logs = try (0..<days).map { day in
        var log = try dose(code, mass)
        let instant = try Instant(start.date.addingTimeInterval(Double(day) * 86400))
        log.date = try LocalDate(String(instant.description.prefix(10)))
        log.createdAt = instant
        log.updatedAt = instant
        return log
      }
      let result = try HormoneEstimator.run(r, medicationLogs: logs)
      return try #require(result.at(Instant(timestamp)).total)
    }
    let fixed = set == "Transmtf" || set == "Kira"
    let cpa = try estimate(.cyproteroneAcetate, "CPA", 100, days: 1, at: "2026-01-01T12:00:00Z")
    let low = try estimate(.cyproteroneAcetate, "CPA", 2, days: 1, at: "2026-01-01T10:36:00Z")
    #expect(abs(low - (fixed ? 4.97145470572695 : 4.891177484837635)) < 1e-8)
    let cpa28 = try estimate(.cyproteroneAcetate, "CPA", 10, days: 28, at: "2026-01-29T09:00:00Z")
    let bica = try estimate(.bicalutamide, "BICA", 50, days: 1, at: "2026-01-02T16:00:00Z")
    let bica60 = try estimate(.bicalutamide, "BICA", 50, days: 60, at: "2026-03-02T09:00:00Z")
    let heavier = try estimate(
      .bicalutamide, "BICA", 50, days: 1, at: "2026-01-02T16:00:00Z", kg: 90)
    #expect(abs(cpa - (fixed ? 285.7974316979632 : 284.9988856537512)) < 1e-8)
    #expect(abs(cpa28 - (fixed ? 14.323094355698817 : 14.709283122050923)) < 1e-8)
    #expect(abs(bica - (fixed ? 851.0538215111225 : 266.71629422188744)) < 1e-8)
    #expect(abs(bica60 - (fixed ? 8146.451470177394 : 2544.405661035239)) < 1e-8)
    #expect(abs(heavier - (fixed ? bica : bica * 70 / 90)) < 1e-8)
  }

  @Test func oralHistoryIgnoresUnmatchedPatchRemoval() throws {
    var removal = try dose("E2", 1)
    removal.eventType = .patchRemoved
    removal.route = .transdermalPatch
    removal.startEventId = UUID()
    removal.snapshot = nil
    var r = try request(.cyproteroneAcetate)
    let logs = try [dose("CPA", 100), removal]
    let result = try HormoneEstimator.run(r, medicationLogs: logs)
    #expect(result.doseDiagnostics.isEmpty)
    #expect(try result.at(Instant("2026-01-01T12:00:00Z")).total != nil)
    var adjustment = RouteAdjustment(compoundCode: "CPA", route: .oral, source: "Test")
    adjustment.fastFraction = 1
    r.routeAdjustments = [adjustment]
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
