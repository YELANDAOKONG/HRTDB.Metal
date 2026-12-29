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
      planId: plan.id, medicationId: med, route: .oral, quantity: 1, unit: .tablet, utcTime: clock,
      weekdays: [.thursday])
  ]
  data.medicationPlans = [plan]
  try data.medicationLogs[0].linkSchedule(#require(plan.occurrences(on: day).first))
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
    profileId: profile, modelName: "Test", modelVersion: "1", medicationId: med, route: .oral,
    markerId: marker.id, fitMethod: "Test", fittedAt: instant)
  model.parameters = [.init(modelId: model.id, name: "a", value: 1, unit: "1")]
  model.observations = [
    .init(
      modelId: model.id, labItemId: result.id, collectedAt: instant, observed: 37, predicted: 36,
      unit: "pg/mL")
  ]
  data.personalPkModels = [model]
  return data
}
@Test(arguments: DataFormat.allCases) func allRecords(_ format: DataFormat) throws {
  let source = try completeDataset()
  let encoded = try HrtDbData.export(source, format: format)
  #expect(try HrtDbData.decode(encoded, format: format) == source)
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
  let database = try HrtDbContext(inMemory: .encrypted(.init(size: .bits256)))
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
    { $0.personalPkModels[0].profileId = $0.profiles[1].id },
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
func residualCompatibility(_ format: DataFormat) throws {
  var snapshot = try completeDataset()
  for predicted in [Decimal(36), 37, 38] {
    snapshot.personalPkModels[0].observations[0].predicted = predicted
    let draft = try HrtDbData.export(snapshot, format: format, compatibility: .protocolDraft)
    #expect(try HrtDbData.export(snapshot, format: format) == draft)
    #expect(try HrtDbData.decode(draft, format: format) == snapshot)
    #expect(draft.range(of: Data("Residual".utf8)) != nil)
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
