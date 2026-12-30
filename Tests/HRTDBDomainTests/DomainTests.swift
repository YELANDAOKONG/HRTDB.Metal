import Foundation
import HRTDBDomain
import Testing

struct MedicationPlanTests {
  @Test func inclusiveInterval() throws {
    let start = try LocalDate("2024-02-28")
    var plan = MedicationPlan(
      profileId: UUID(), name: "Plan", startsOn: start, endsOn: try LocalDate("2024-03-01"))
    let dose = PlanDose(
      planId: plan.id, dose: .init(medicationId: UUID(), quantity: 1, unit: .tablet, route: .oral),
      utcTime: try LocalTime("09:15:00.0000000"), intervalDays: 2, weekdays: [.friday])
    plan.doses = [dose]
    #expect(try plan.occurrences(on: start).isEmpty)
    #expect(try plan.occurrences(on: LocalDate("2024-02-29")).isEmpty)
    let occurrence = try #require(plan.occurrences(on: LocalDate("2024-03-01")).first)
    #expect(occurrence.scheduledAt.description == "2024-03-01T09:15:00.0000000Z")
    var log = MedicationLog(profileId: plan.profileId, date: start, route: .oral)
    try log.linkSchedule(occurrence)
    #expect(log.plannedDose?.quantity == 1)
    #expect(log.dose == nil)
    plan.archivedAt = .now
    #expect(try plan.occurrences(on: LocalDate("2024-03-01")).isEmpty)
  }
}

struct GeneralVersionTests {
  @Test func precedence() throws {
    let v = GeneralVersion(major: 1, minor: 2, patch: 3, revision: 4, type: .preview, tag: "tag")
    #expect(Set([v, GeneralVersion(major: 1, minor: 2, patch: 3, revision: 4)]).count == 1)
    #expect(try v.incrementing(.major) == GeneralVersion(major: 2))
    #expect(try v.incrementing(.minor) == GeneralVersion(major: 1, minor: 3))
    #expect(try v.incrementing(.patch) == GeneralVersion(major: 1, minor: 2, patch: 4))
    #expect(try v.incrementing(.revision).tag == "tag")
    #expect(try v.incrementing(.revision) > v)
  }
  @Test func invalid() {
    #expect(throws: HRTError.unsupportedVersion) { try GeneralVersion(major: -1).validate() }
    #expect(throws: HRTError.unsupportedVersion) {
      try GeneralVersion(tag: String(repeating: "a", count: 65)).validate()
    }
    #expect(throws: HRTError.unsupportedVersion) {
      try GeneralVersion(patch: .max).incrementing(.patch)
    }
  }
}
struct ModelTimeTests {
  @Test(arguments: [
    "0001-01-01T00:00:00.0000000Z", "2000-02-29T08:30:57.0123456Z", "9999-12-31T23:59:59.9999999Z",
  ])
  func exact(_ text: String) throws {
    let t = try Instant(text)
    #expect(t.description == text)
    #expect(try JSONDecoder().decode(Instant.self, from: JSONEncoder().encode(t)) == t)
  }
  @Test(arguments: [
    "0001-01-01T00:00:00+00:01", "2026-12-31T24:00:00Z", "2026-12-31T21:00:00+14:01",
    "2026-12-31T21:00:00", "2026-02-29T00:00:00Z", "9999-12-31T23:59:59-08:00",
  ])
  func invalid(_ text: String) { #expect(throws: HRTError.invalidTime) { try Instant(text) } }
}
struct InventoryLotTests {
  @Test func balances() throws {
    var lot = InventoryLot(profileId: UUID(), medicationId: UUID(), unit: .ml, lowStockThreshold: 1)
    for entry in [
      StockEntry(action: .receipt, quantity: 10), .init(action: .loss, quantity: 2),
      .init(action: .use, quantity: 4),
    ] { try lot.record(entry) }
    #expect(try lot.remaining == 4)
    try lot.record(.init(action: .recount, quantity: 0))
    #expect(try lot.isLow)
    var conflict = lot.entries[0]
    conflict.quantity = 99
    #expect(throws: HRTError.invalidStock) { try lot.record(conflict) }
    #expect(throws: HRTError.invalidStock) { try lot.record(.init(action: .receipt, quantity: 0)) }
    #expect(throws: HRTError.invalidStock) { try lot.record(.init(action: .recount, quantity: -1)) }
  }
}
struct PkObservationTests {
  @Test func residual() {
    let o = PkObservation(
      modelId: UUID(), labItemId: UUID(), collectedAt: .now, observed: 3, predicted: 5,
      unit: "pg/mL")
    #expect(o.residual == -2)
  }
}
