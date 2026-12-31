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
    model.parameters = [
      .init(modelId: model.id, name: "ExposureMultiplier", unit: "1", values: [.init(value: 99)])
    ]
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

extension OyamaTests {
  @Test func timeDependentWeight() throws {
    var log = try dose("EV", 5)
    log.route = .intramuscularInjection
    var r = try request(.estradiol)
    let base = try HormoneEstimator.run(r, medicationLogs: [log])
    log.bodyWeightKg = 80
    var another = try dose("CPA", 1)
    another.time = try LocalTime("12:00:00.0000000")
    another.bodyWeightKg = 60
    let measurement = BodyMeasurementRecord(
      createdAt: start, updatedAt: start, profileId: profile, date: log.date, time: another.time,
      weight: 90, weightUnit: .kilogram)
    var unknown = measurement
    unknown.time = nil
    unknown.weight = 40
    var future = measurement
    future.createdAt = try Instant("2026-02-01T10:00:00Z")
    future.weight = 50
    r.weightHistory = [measurement, unknown, future]
    let result = try HormoneEstimator.run(r, medicationLogs: [log, another])
    for (hour, kg) in [("10", 80.0), ("12", 90.0), ("14", 90.0)] {
      let t = try Instant("2026-01-01T" + hour + ":00:00Z")
      #expect(base.at(t).exogenous > 0)
      #expect(abs(result.at(t).exogenous - base.at(t).exogenous * 70 / kg) < 1e-9)
    }
    var conflict = measurement
    conflict.id = UUID()
    conflict.weight = 95
    r.weightHistory.append(conflict)
    #expect(throws: HRTError.invalidRequest) { try HormoneEstimator.run(r, medicationLogs: [log]) }
  }

  @Test func singleDosePrecedence() throws {
    var log = try dose("E2", 1)
    log.route = .sublingual
    var r = try request(.estradiol)
    let missing = try HormoneEstimator.run(r, medicationLogs: [log])
    #expect(missing.doseDiagnostics.first?.issue == .missingSublingualDuration)
    var adjustment = RouteAdjustment(compoundCode: "E2", route: .sublingual, source: "Test")
    adjustment.fastFraction = 0.08
    r.routeAdjustments = [adjustment]
    log.estimationInputs = [.init(algorithmId: "external", name: "FastFraction", value: 0.99)]
    func fraction() throws -> Double? {
      try HormoneEstimator.run(r, medicationLogs: [log]).appliedParameters.first?.parameters
        .fastFraction
    }
    #expect(try fraction() == 0.08)
    log.estimationInputs.append(
      .init(algorithmId: r.model.rawValue, name: "FastFraction", value: 0.12, unit: "1"))
    #expect(try fraction() == 0.12)
    log.estimationInputs[1].unit = "mg"
    #expect(throws: HRTError.invalidRequest) { try fraction() }
  }

  @Test func oyamaGelSite() throws {
    var log = try dose("E2", 1.5)
    log.route = .transdermalGel
    var r = try request(.estradiol)
    r.parameterSetId = "Oyama"
    log.administration.site = .init(region: .thigh)
    let thigh = try HormoneEstimator.run(r, medicationLogs: [log])
    log.administration.site = .init(region: .scrotum)
    let scrotal = try HormoneEstimator.run(r, medicationLogs: [log])
    let t = try Instant("2026-01-02T09:00:00Z")
    #expect(thigh.at(t).exogenous > 0)
    #expect(abs(scrotal.at(t).exogenous - 5 * thigh.at(t).exogenous) < 1e-8)
    #expect(!scrotal.doseDiagnostics.contains { $0.issue == .unrecognizedApplicationSite })
  }

  @Test(arguments: ["Transmtf", "Kira"]) func topicalExposure(_ set: String) throws {
    let med = Medication(
      profileId: profile, genericName: "Estradiol", brandName: "Divigel", substanceCode: "E2",
      category: .estrogen,
      compoundInfo: .init(ingredients: [
        .init(substanceName: "Estradiol", substanceCode: "E2", strength: 1, perUnit: .gram)
      ]))
    var log = try dose("E2", 1)
    try log.recordAdministration(
      .init(medicationId: med.id, quantity: 1, unit: .gram, route: .transdermalGel), product: med)
    var r = try request(.estradiol)
    r.model = .dualDepotWithLayeredGel
    r.parameterSetId = set
    func run() throws -> EstimationResult { try HormoneEstimator.run(r, medicationLogs: [log]) }
    #expect(try run().doseDiagnostics.first?.issue == .unsupportedGelApplication)
    log.administration.site = .init(region: .thigh)
    let baseline = try run()
    for (product, factor) in [(TopicalProduct.sunscreen, 0.84), (.moisturizer, 1.38)] {
      log.administration.gel = .init(coApplied: product)
      #expect(try run().appliedParameters.first?.exposureMultiplier == factor)
    }
    log.administration = .init(
      site: .init(region: try BodyRegion("external.site")),
      gel: .init(coApplied: try TopicalProduct("external")))
    let other = try run()
    let t = try Instant("2026-01-01T11:00:00Z")
    #expect(other.at(t).exogenous == baseline.at(t).exogenous)
    #expect(other.doseDiagnostics.contains { $0.issue == .unrecognizedApplicationSite })
    #expect(other.doseDiagnostics.contains { $0.issue == .unmodeledTopicalProduct })
  }

  @Test func directPatchWithoutLoadedMass() throws {
    var log = try dose("E2", 1)
    try log.recordAdministration(
      .init(
        device: .init(name: "Estradiol", code: "E2"), quantity: 1, unit: .patch,
        route: .transdermalPatch, administration: .init(patch: .init(releaseMcgPerDay: 50))))
    let end = try MedicationLog(
      createdAt: start, updatedAt: start, profileId: profile, date: LocalDate("2026-01-03"),
      time: log.time, eventType: .patchRemoved, startEventId: log.id, route: log.route)
    var r = try request(.estradiol)
    r.parameterSetId = "Kira"
    let result = try HormoneEstimator.run(r, medicationLogs: [log, end])
    let applied = try #require(result.appliedParameters.first)
    #expect(applied.wearHours == 48)
    #expect(applied.patchInputMgPerHour == 50.0 / 24000)
    #expect(applied.activeMassMg == nil)
    #expect(try result.at(Instant("2026-01-02T09:00:00Z")).exogenous > 0)
  }
}

extension OyamaTests {
  @Test func kiraVolumeAndHoldPresets() throws {
    let presets: [SublingualDetails] = [.quick, .casual, .standard, .strict]
    #expect(presets.map(\.durationMinutes) == [2, 5, 10, 15])
    var log = try dose("E2", 1)
    log.route = .sublingual
    log.administration.sublingual = .init(durationMinutes: 7.5)
    var r = try request(.estradiol)
    r.parameterSetId = "Kira"
    let time = try Instant("2026-01-01T10:00:00Z")
    let reference = try HormoneEstimator.run(r, medicationLogs: [log])
    let fraction = try #require(reference.appliedParameters.first?.parameters.fastFraction)
    #expect(abs(fraction - 0.045) < 1e-12)
    for (kg, effective) in [(40.0, 45.0), (45, 45), (46.5, 46.125), (48, 48), (55, 55)] {
      r.bodyWeightKg = kg
      let estimate = try HormoneEstimator.run(r, medicationLogs: [log])
      let expected = reference.at(time).exogenous * 70 / effective
      #expect(abs(estimate.at(time).exogenous - expected) < 1e-9)
    }
  }
}
