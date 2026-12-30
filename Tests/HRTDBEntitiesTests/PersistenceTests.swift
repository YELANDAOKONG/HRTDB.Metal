import CryptoKit
import Foundation
import HRTDBData
import HRTDBDomain
import HRTDBEntities
import Testing

private func database() -> DataSnapshot {
  let p = Profile(displayName: "Example")
  let medication = Medication(
    profileId: p.id, genericName: "EV", substanceCode: "EV", category: .estrogen,
    compoundInfo: .init(ingredients: [.init(substanceName: "EV", strength: 2, perUnit: .tablet)]))
  return DataSnapshot(profiles: [p], medications: [medication])
}
struct DomainPersistenceTests {
  @Test func encryptedDiskRoundTrip() async throws {
    let dir = URL.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let file = dir.appending(path: "records.store")
    let key = SymmetricKey(size: .bits256)
    let db = try HrtDbContext(url: file, protection: .encrypted(key))
    let saved = try await db.transaction { $0 = database() }
    let reopened = try HrtDbContext(url: file, protection: .encrypted(key))
    let loaded = try await reopened.read()
    #expect(loaded.snapshot == saved.snapshot)
    #expect(loaded.id == saved.id)
    let wrong = try HrtDbContext(url: file, protection: .encrypted(.init(size: .bits256)))
    await #expect(throws: (any Error).self) { try await wrong.read() }
  }
  @Test func atomicRollbackAndConflict() async throws {
    let db = try HrtDbContext()
    let a = try await db.transaction { $0 = database() }
    let b = try await db.transaction(expecting: a.id) { $0.profiles[0].displayName = "Changed" }
    #expect(a.snapshot.profiles[0].createdAt == b.snapshot.profiles[0].createdAt)
    #expect(a.snapshot.profiles[0].updatedAt < b.snapshot.profiles[0].updatedAt)
    await #expect(throws: HRTError.conflict) {
      try await db.transaction(expecting: a.id) { $0.profiles = [] }
    }
    await #expect(throws: HRTError.invalidReference) {
      try await db.transaction { $0.profiles = [] }
    }
    let current = try await db.read()
    #expect(current.id == b.id)
    #expect(current.snapshot == b.snapshot)
  }
  @Test func reportTimeNeedsDate() async throws {
    let db = try HrtDbContext()
    await #expect(throws: HRTError.invalidDocument) {
      try await db.transaction { s in
        s = database()
        s.labReports = [
          .init(
            profileId: s.profiles[0].id, collectionDate: try LocalDate("2026-02-01"),
            reportTime: try LocalTime("13:00:00.0000000"))
        ]
      }
    }
  }
  @Test(arguments: [true, false]) func pairedDevices(_ patch: Bool) async throws {
    let db = try HrtDbContext()
    let result = try await db.transaction { s in
      s = database()
      let m = s.medications[0]
      let day = try LocalDate("2026-04-12")
      let a = MedicationLog(
        profileId: m.profileId, medicationId: m.id, date: day,
        eventType: patch ? .patchApplied : .implantInserted, dose: 1,
        doseUnit: patch ? .patch : .implant, route: patch ? .transdermalPatch : .implant)
      let b = MedicationLog(
        profileId: m.profileId, medicationId: m.id, date: day,
        eventType: patch ? .patchRemoved : .implantRemoved, startEventId: a.id, route: a.route)
      s.medicationLogs = [b, a]
    }
    #expect(result.snapshot.medicationLogs[0].snapshot == nil)
    #expect(result.snapshot.medicationLogs[1].snapshot != nil)
    await #expect(throws: HRTError.invalidDocument) {
      try await db.transaction { $0.medicationLogs[0].date = try LocalDate("2026-04-11") }
    }
  }
}
struct MedicationEntryTests {
  @Test func historyAndLot() async throws {
    let db = try HrtDbContext()
    _ = try await db.transaction { s in
      s = database()
      let m = s.medications[0]
      let lot = InventoryLot(
        profileId: m.profileId, medicationId: m.id, unit: .tablet,
        entries: [.init(action: .receipt, quantity: 5)])
      s.inventoryLots = [lot]
      s.medicationLogs = [
        MedicationLog(
          profileId: m.profileId, medicationId: m.id, inventoryLotId: lot.id,
          date: try LocalDate("2026-03-17"), dose: 1, doseUnit: .tablet, route: .oral)
      ]
    }
    let saved = try await db.transaction { s in
      s.medications[0].compoundInfo?.ingredients[0].strength = 10
      s.medicationLogs[0].dose = 2
    }
    #expect(saved.snapshot.medicationLogs.first?.snapshot?.ingredients.first?.compoundMassMg == 4)
    #expect(try saved.snapshot.inventoryLots[0].remaining == 5)
    await #expect(throws: (any Error).self) {
      try await db.transaction { $0.medicationLogs[0].status = .missed }
    }
  }
  @Test(arguments: [RouteOfAdministration.transdermalGel, .sublingual]) func missingRouteDetails(
    _ route: RouteOfAdministration
  ) async throws {
    let db = try HrtDbContext()
    let saved = try await db.transaction { s in
      s = database()
      let m = s.medications[0]
      s.medicationLogs = [
        .init(
          profileId: m.profileId, medicationId: m.id, date: try LocalDate("2026-04-01"), dose: 1,
          doseUnit: .mg, route: route)
      ]
    }
    #expect(saved.snapshot.medicationLogs[0].administration == AdministrationDetails())
    #expect(try await db.read().snapshot == saved.snapshot)
  }
}
struct ProfileOwnershipTests {
  @Test func journalDeletion() async throws {
    let db = try HrtDbContext()
    _ = try await db.transaction { s in
      s = database()
      let p = s.profiles[0]
      let d = SymptomDefinition(profileId: p.id, name: "Nausea")
      let j = JournalRecord(profileId: p.id, date: try LocalDate("2025-02-01"))
      s.journalRecords = [j]
      s.symptomDefinitions = [d]
      s.symptomRecords = [
        .init(profileId: p.id, symptomDefinitionId: d.id, journalRecordId: j.id, startedAt: .now)
      ]
    }
    let saved = try await db.transaction { $0.journalRecords = [] }
    #expect(saved.snapshot.symptomRecords[0].journalRecordId == nil)
    await #expect(throws: HRTError.invalidReference) {
      try await db.transaction { s in
        let other = Profile()
        s.profiles.append(other)
        s.symptomDefinitions[0].profileId = other.id
      }
    }
  }
}
