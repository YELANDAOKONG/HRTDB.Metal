import Foundation
import HRTDB
import Testing

/// Every root collection and every owned child type participate in a single
/// dataset, including an archived record and an observation from a previous fit.
func completeDataset() throws -> DataSnapshot {
  var data = try sample()
  let profile = data.profiles[0].id
  let med = data.medications[0].id
  let day = try LocalDate("2024-02-29")
  let clock = try LocalTime("09:00:00.0000000")
  let instant = Instant(date: day, time: clock)
  var plan = MedicationPlan(profileId: profile, name: "Test schedule", startsOn: day)
  plan.doses = [
    PlanDose(
      planId: plan.id, dose: .init(medicationId: med, quantity: 1, unit: .tablet, route: .oral),
      utcTime: clock,
      weekdays: [.thursday])
  ]
  data.medicationPlans = [plan]
  try data.medicationLogs[0].linkSchedule(#require(plan.occurrences(on: day).first))
  data.medicationTemplates = [
    .init(
      profileId: profile, name: "Test gel",
      dose: .init(
        directIngredients: [.init(name: "Estradiol", code: "E2", massMg: 1)],
        route: .transdermalGel,
        administration: .init(
          site: .init(region: try BodyRegion("example.site"), side: .left),
          gel: .init(areaCm2: 100, washAfterHours: 2, coApplied: .sunscreen))))
  ]
  var fixed = data.medicationTemplates[0].makePlanDose(planId: plan.id)
  fixed.recurrence = .fixedInterval
  fixed.anchorAt = instant
  fixed.interval = try TimeSpan("3.12:00:00")
  data.medicationPlans[0].doses.append(fixed)
  data.medicationLogs[0].estimationInputs = [
    .init(algorithmId: "External", name: "Scale", value: 1)
  ]
  let lot = InventoryLot(
    profileId: profile, medicationId: med, unit: .tablet,
    entries: [.init(action: .receipt, quantity: 14), .init(action: .use, quantity: 2)])
  data.inventoryLots = [lot]
  data.medicationLogs[0].inventoryLotId = lot.id
  let marker = data.labMarkers[0]
  var report = LabReport(
    profileId: profile, collectionDate: day, collectionTime: clock, reportDate: day,
    reportTime: clock)
  let result = LabItem(
    reportId: report.id, markerId: marker.id, value: 37, unit: .pgPerMl, reportedValue: "37",
    reportedUnit: "pg/mL", calibrationReview: .reviewed, reviewedAt: instant)
  report.items = [result]
  report.sourceKind = .documentExtraction
  report.sourceText = "Report"
  report.location = "Example"
  report.assayMethod = "Example method"
  report.items[0].sourceLine = "37 pg/mL"
  data.labReports = [report]
  data.bodyMeasurementRecords = [
    .init(
      profileId: profile, date: day, weight: 70, weightUnit: .kilogram,
      bust: 90, bustUnit: .centimeter, underbust: 30, underbustUnit: .inch,
      waist: 68, waistUnit: .centimeter, hips: 37, hipsUnit: .inch)
  ]
  data.generalMeasurementRecords = [
    .init(profileId: profile, date: day, type: .heartRate, value: 72, unit: .beatsPerMinute)
  ]
  let journal = JournalRecord(profileId: profile, date: day, moodScore: 0.75, content: "Sample")
  data.journalRecords = [journal]
  data.milestones = [
    Milestone(
      archivedAt: instant, profileId: profile, name: "  Name change  ", date: day, notes: "Sample"),
    Milestone(profileId: profile, name: "Planned milestone", date: try LocalDate("2030-02-03")),
  ]
  data.medicalEvents = [
    MedicalEvent(
      archivedAt: .now, profileId: profile, type: .other, title: "Archived event", date: day)
  ]
  let definition = SymptomDefinition(profileId: profile, name: "Example")
  data.symptomDefinitions = [definition]
  data.symptomRecords = [
    .init(
      profileId: profile, symptomDefinitionId: definition.id, journalRecordId: journal.id,
      startedAt: instant, severity: 2)
  ]
  var model = PersonalPkModel(
    profileId: profile, targetId: "Estradiol", algorithmId: "DualDepot", parameterSetId: "HRTDB",
    modelName: "Test", modelVersion: "1",
    markerId: marker.id, fitMethod: "Test", fittedAt: instant)
  model.parameters = [.init(modelId: model.id, name: "a", unit: "1", values: [.init(value: 1)])]
  model.parameters.append(
    .init(
      modelId: model.id, name: "State", shape: .matrix, rows: 2, columns: 2,
      values: [
        .init(value: 1, at: instant), .init(column: 1, value: 0, at: instant),
        .init(row: 1, value: 0, at: instant), .init(row: 1, column: 1, value: 1, at: instant),
      ]))
  model.observations = [
    .init(
      modelId: model.id, labItemId: result.id, collectedAt: instant, observed: 37, predicted: 36,
      unit: "pg/mL")
  ]
  model.routeAdjustments = [
    .init(modelId: model.id, compoundCode: "EV", route: .oral, medicationId: med, source: "Sample")
  ]
  data.personalPkModels = [model]
  data.estimationPreferences = [
    .init(
      profileId: profile, targetId: "Estradiol", algorithmId: "DualDepot", parameterSetId: "HRTDB",
      personalPkModelId: model.id, calibrationMethodId: "None",
      settings: [.init(name: "Baseline", decimalValue: 15, unit: "pg/mL")]),
    .init(
      profileId: profile, targetId: "CyproteroneAcetate", algorithmId: "DualDepot",
      parameterSetId: "HRTDB", calibrationMethodId: "None"),
  ]
  return data
}
@Test(arguments: DataFormat.allCases) func allRecords(_ format: DataFormat) throws {
  let source = try completeDataset()
  let encoded = try HrtDbData.export(source, format: format)
  #expect(try HrtDbData.decode(encoded, format: format) == source)
}
@Test func invalidMilestonesAreRejected() throws {
  var snapshot = try completeDataset()
  let milestone = try #require(snapshot.milestones.first)
  snapshot.milestones = [milestone, milestone]
  #expect(throws: HRTError.invalidReference) { try HrtDbData.export(snapshot) }
  snapshot.milestones = [Milestone(profileId: UUID(), name: milestone.name, date: milestone.date)]
  #expect(throws: HRTError.invalidReference) { try HrtDbData.export(snapshot) }
  snapshot.milestones = [
    Milestone(profileId: milestone.profileId, name: " \t", date: milestone.date)
  ]
  #expect(throws: HRTError.invalidDocument) { try HrtDbData.export(snapshot) }
}

@Test func measurementPairs() async throws {
  let db = try HrtDbContext()
  let saved = try await db.transaction { $0 = try completeDataset() }
  let invalid: [@Sendable (inout BodyMeasurementRecord) -> Void] = [
    { $0.bustUnit = nil }, { $0.underbust = nil }, { $0.waist = 0 }, { $0.hips = -1 },
    { $0 = .init(profileId: $0.profileId, date: $0.date) },
  ]
  for change in invalid {
    var snapshot = saved.snapshot
    change(&snapshot.bodyMeasurementRecords[0])
    #expect(throws: HRTError.invalidDocument) { try HrtDbData.export(snapshot) }
    await #expect(throws: HRTError.invalidDocument) {
      try await db.transaction { change(&$0.bodyMeasurementRecords[0]) }
    }
  }
  #expect(try await db.read().snapshot == saved.snapshot)
}

@Test func fullPersistence() async throws {
  let dir = URL.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let database = try await EncryptedDatabase.open(
    url: dir.appending(path: "full.store"), credentials: .key(.init(size: .bits256)))
  let saved = try await database.transaction { $0 = try completeDataset() }
  let loaded = try await database.read()
  #expect(loaded.snapshot == saved.snapshot)
  let edit = try await database.transaction(expecting: loaded.id) { s in
    s.labReports[0].items[0].value = 40
  }
  let item = edit.snapshot.labReports[0].items[0]
  #expect(item.calibrationReview == .unreviewed && item.reviewedAt == nil)
  #expect(edit.snapshot.personalPkModels[0].observations[0].observed == 37)
  #expect(try edit.snapshot.inventoryLots[0].remaining == 12)
  let original = try await database.replace(with: loaded.snapshot, expecting: edit.id)
  #expect(original.snapshot == loaded.snapshot)
}
@Test func profileIsolation() async throws {
  let db = try HrtDbContext()
  _ = try await db.transaction { $0 = try completeDataset() }
  let changes: [@Sendable (inout DataSnapshot) -> Void] = [
    { $0.inventoryLots[0].profileId = $0.profiles[1].id },
    { $0.medicationLogs[0].profileId = $0.profiles[1].id },
    { $0.medicationPlans[0].profileId = $0.profiles[1].id },
    { $0.estimationPreferences[0].profileId = $0.profiles[1].id },
    { $0.labReports[0].profileId = $0.profiles[1].id },
    { $0.journalRecords[0].profileId = $0.profiles[1].id },
    { $0.symptomRecords[0].profileId = $0.profiles[1].id },
    {
      $0.labMarkers[0].isBuiltIn = false
      $0.labMarkers[0].profileId = $0.profiles[1].id
    },
    { $0.attachments[0].journalRecordId = $0.journalRecords[0].id },
  ]
  for change in changes {
    await #expect(throws: HRTError.invalidReference) {
      try await db.transaction { s in
        s.profiles.append(Profile())
        change(&s)
      }
    }
  }
  let result = try await db.read()
  #expect(result.snapshot.profiles.count == 1)
}

@Test(arguments: DataFormat.allCases)
func residualRoundTrip(_ format: DataFormat) throws {
  var snapshot = try completeDataset()
  for predicted in [Decimal(36), 37, 38] {
    snapshot.personalPkModels[0].observations[0].predicted = predicted
    let encoded = try HrtDbData.export(snapshot, format: format)
    #expect(try HrtDbData.decode(encoded, format: format) == snapshot)
    #expect(encoded.range(of: Data("Residual".utf8)) != nil)
  }
}

@Test func residualImportUsesFitValues() throws {
  let snapshot = try completeDataset()
  let text = String(decoding: try HrtDbData.export(snapshot), as: UTF8.self)
  let field = #""Residual":1"#
  #expect(text.contains(field))
  for bad in ["", #""Residual":null,"#, #""Residual":"1","#] {
    let invalid = text.replacingOccurrences(of: field + ",", with: bad)
    #expect(throws: HRTError.invalidDocument) { try HrtDbData.decode(Data(invalid.utf8)) }
  }
  let wrong = text.replacingOccurrences(of: field, with: #""Residual":2"#)
  let decoded = try HrtDbData.decode(Data(wrong.utf8))
  #expect(decoded.personalPkModels[0].observations[0].residual == 1)
  #expect(try HrtDbData.export(decoded) == Data(text.utf8))
}

@Test func estimationPreferenceIntegrity() async throws {
  let db = try HrtDbContext()
  let saved = try await db.transaction { s in
    s = try completeDataset()
    for _ in 0..<2 {
      var archived = s.estimationPreferences[0]
      archived.id = UUID()
      archived.archivedAt = .now
      s.estimationPreferences.append(archived)
    }
  }
  let invalid: [@Sendable (inout DataSnapshot) -> Void] = [
    { $0.estimationPreferences[2].archivedAt = nil },
    { $0.estimationPreferences[0].settings[0].booleanValue = false },
    { $0.estimationPreferences[0].settings.append(.init(name: "Baseline", decimalValue: 1)) },
    { $0.estimationPreferences[0].algorithmId = "Other" },
    { $0.personalPkModels[0].archivedAt = .now },
    {
      $0.personalPkModels[0].routeAdjustments[0].settings = [.init(name: "Scale", decimalValue: 1)]
    },
    { $0.labReports[0].items[0].markerId = UUID() },
    { $0.personalPkModels.removeAll() },
    { s in
      let model = s.personalPkModels[0]
      s.personalPkModels.append(
        .init(
          profileId: model.profileId, targetId: "Other", algorithmId: "Custom",
          parameterSetId: "Demo", seriesId: model.seriesId, modelName: "Example", modelVersion: "1",
          revision: 2))
    },
  ]
  for change in invalid {
    await #expect(throws: HRTError.self) { try await db.transaction { change(&$0) } }
  }
  #expect(try await db.read().snapshot == saved.snapshot)
  var replacement = saved.snapshot
  replacement.personalPkModels[0].observations[0].observed = 99
  await #expect(throws: HRTError.conflict) {
    try await db.replace(with: replacement, expecting: saved.id)
  }
  let archived = try await db.transaction { s in
    s.estimationPreferences[0].personalPkModelId = nil
    s.personalPkModels[0].archivedAt = .now
    s.labReports[0].items[0].archivedAt = .now
    s.labReports[0].items[0].value = 50
  }
  #expect(archived.snapshot.personalPkModels[0].observations[0].observed == 37)
  let deleted = try await db.transaction { $0 = DataSnapshot() }
  #expect(deleted.snapshot.personalPkModels.isEmpty)
}

@Test func fitRequiresEligibleEvidence() async throws {
  let db = try HrtDbContext()
  await #expect(throws: HRTError.invalidReference) {
    try await db.transaction { s in
      s = try completeDataset()
      s.labReports[0].archivedAt = .now
    }
  }
  await #expect(throws: HRTError.invalidReference) {
    try await db.transaction { s in
      s = try completeDataset()
      s.labReports[0].items[0].archivedAt = .now
    }
  }
}

@Test(arguments: [true, false])
func directDeviceHistory(_ patch: Bool) async throws {
  let db = try HrtDbContext()
  let profile = Profile()
  let day = try LocalDate("2026-01-01")
  let route: RouteOfAdministration = patch ? .transdermalPatch : .implant
  try await db.transaction { data in
    data.profiles = [profile]
    var start = MedicationLog(profileId: profile.id, date: day, route: route)
    try start.recordAdministration(
      .init(
        device: .init(name: "Estradiol", code: "E2"), quantity: 1, unit: patch ? .patch : .implant,
        route: route, administration: patch ? .init(patch: .init(releaseMcgPerDay: 50)) : .init()))
    let end = MedicationLog(
      profileId: profile.id, date: day, eventType: patch ? .patchRemoved : .implantRemoved,
      startEventId: start.id, route: route)
    data.medicationLogs = [start, end]
  }
  let data = try await db.read().snapshot
  let matches = data.medicationLogs(profileId: profile.id, containing: "e2")
  #expect(matches.count == 1)
  #expect(matches.first?.snapshot?.ingredients.first?.compoundMassMg == nil)
  #expect(data.medicationLogs(profileId: UUID(), containing: "E2").isEmpty)
  #expect(try HrtDbData.decode(HrtDbData.export(data)) == data)
  await #expect(throws: HRTError.invalidReference) {
    try await db.transaction { data in
      var duplicate = data.medicationLogs[1]
      duplicate.id = UUID()
      data.medicationLogs.append(duplicate)
    }
  }
}

@Test func ingredientQueriesUseCapturedHistory() throws {
  var s = try sample()
  let id = s.profiles[0].id
  #expect(s.medications(profileId: id, containing: "ev").count == 1)
  s.medications[0].substanceCode = nil
  #expect(s.medications(profileId: id, containing: "EV").count == 1)
  s.medications[0].compoundInfo = nil
  #expect(s.medications(profileId: id, containing: "EV").isEmpty)
  #expect(s.medicationLogs(profileId: id, containing: "EV").count == 1)
  #expect(s.medicationLogs(profileId: id, containing: "E2").isEmpty)
}

@Test(arguments: DataFormat.allCases) func calibrationSettingsRoundTrip(_ format: DataFormat) throws
{
  var source = try completeDataset()
  var preference = source.estimationPreferences[0]
  preference.markerId = source.labMarkers[0].id
  preference.calibrationMethodId = "Mcmc"
  preference.settings += [
    .init(name: "Parameters", textValue: "AmplitudeClearance"),
    .init(name: "History", textValue: "Forward"),
    .init(name: "Routes", textValue: "Independent"),
    .init(name: "Fallback", textValue: "Population"),
    .init(name: "Mcmc.Seed", decimalValue: 0),
    .init(name: "Mcmc.ProposalSd", decimalValue: 0.125),
    .init(name: "CpaInteraction.ApplyCpaInhibitionToEstradiol", booleanValue: false),
    .init(name: "CpaInteraction.HalfMaxNgPerMl", decimalValue: 50, unit: "ng/mL"),
  ]
  source.estimationPreferences[0] = preference
  let encoded = try HrtDbData.export(source, format: format)
  #expect(try HrtDbData.decode(encoded, format: format) == source)
}

@Test func encryptedRelationalQueries() async throws {
  let dir = URL.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let file = dir.appending(path: "queries.store")
  let key = DataEncryptionCredentials.key(.init(size: .bits256))
  let db = try await EncryptedDatabase.open(url: file, credentials: key)
  let saved = try await db.transaction {
    $0 = try completeDataset()
    $0.medicationLogs[0].sourceApp = "source"
    $0.medicationLogs[0].externalId = "log"
    $0.labReports[0].sourceApp = "source"
    $0.labReports[0].externalId = "report"
    $0.attachments[0].content = Data(repeating: 42, count: 1_048_577)
  }
  let s = saved.snapshot
  let preference = s.estimationPreferences[0]
  let model = s.personalPkModels[0]
  #expect(
    try await db.activeEstimationPreference(profileId: preference.profileId, targetId: preference.targetId)
      == preference)
  #expect(try await db.personalPkModel(seriesId: model.seriesId, revision: model.revision) == model)
  #expect(try await db.personalPkModel(seriesId: model.seriesId, revision: 0) == nil)
  let log = s.medicationLogs[0]
  let profile = log.profileId
  let day = log.date
  #expect(try await db.medicationLogs(profileId: profile, from: day, through: day) == [log])
  #expect(try await db.medicationLogs(profileId: UUID(), from: day, through: day).isEmpty)
  #expect(
    try await db.medicationLog(profileId: profile, sourceApp: "source", externalId: "log") == log)
  #expect(
    try await db.labReport(profileId: profile, sourceApp: "source", externalId: "report")
      == s.labReports[0])
  #expect(try await db.labMarker(profileId: nil, code: s.labMarkers[0].code) == s.labMarkers[0])
  #expect(
    try await db.symptomDefinition(profileId: profile, name: s.symptomDefinitions[0].name)
      == s.symptomDefinitions[0])
  let metadata = try await db.attachmentMetadata()
  #expect(metadata.first?.byteCount == 1_048_577)
  #expect(metadata.first?.fileName == s.attachments[0].fileName)
  #expect(try await db.attachment(id: s.attachments[0].id) == s.attachments[0])
  let revision = try await db.updateMedicationLogNotes(
    id: log.id, notes: "New", expecting: saved.id)
  #expect(try await db.revisionID() == revision)
  await #expect(throws: HRTError.conflict) {
    try await db.updateMedicationLogNotes(id: log.id, notes: nil, expecting: saved.id)
  }
  await db.close()
  let reopened = try await EncryptedDatabase.open(url: file, credentials: key)
  let loaded = try await reopened.read()
  #expect(loaded.snapshot.medicationLogs[0].notes == "New")
  #expect(loaded.snapshot.medicationLogs[0].updatedAt > log.updatedAt)
  #expect(loaded.snapshot.attachments == s.attachments)
  let archived = try await reopened.transaction(expecting: revision) {
    $0.estimationPreferences[0].archivedAt = .now
  }
  #expect(
    try await reopened.activeEstimationPreference(
      profileId: preference.profileId, targetId: preference.targetId) == nil)
  try await reopened.replace(with: DataSnapshot(), expecting: archived.id)
  #expect(try await reopened.read().snapshot == DataSnapshot())
  await reopened.close()
}

@Test func plaintextRelationalQueries() async throws {
  let db = try HrtDbContext()
  let saved = try await db.transaction { $0 = try sample() }
  let log = saved.snapshot.medicationLogs[0]
  #expect(
    try await db.medicationLogs(profileId: log.profileId, from: log.date, through: log.date) == [
      log
    ])
  #expect(try await db.attachment(id: UUID()) == nil)
  let revision = try await db.updateMedicationLogNotes(
    id: log.id, notes: "Edited", expecting: saved.id)
  #expect(try await db.read().id == revision)
}

@Test func plaintextIndexScopes() async throws {
  let db = try HrtDbContext()
  let saved = try await db.transaction {
    $0 = try completeDataset()
    $0.medicationLogs[0].sourceApp = "same"
    $0.medicationLogs[0].externalId = "reference"
    $0.labReports[0].sourceApp = "same"
    $0.labReports[0].externalId = "reference"
  }
  let log = saved.snapshot.medicationLogs[0]
  let report = saved.snapshot.labReports[0]
  #expect(log.profileId == report.profileId)
  #expect(
    try await db.medicationLog(profileId: log.profileId, sourceApp: "same", externalId: "reference")
      == log)
  #expect(
    try await db.labReport(profileId: report.profileId, sourceApp: "same", externalId: "reference")
      == report)
}
