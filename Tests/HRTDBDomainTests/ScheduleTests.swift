import Foundation
import HRTDBDomain
import Testing

struct ScheduleTests {
  @Test func injectionGrouping() {
    #expect(RouteOfAdministration.allCases.filter(\.isInjection).count == 3)
    #expect(RouteOfAdministration.unspecifiedInjection.category == .injection)
    #expect(!RouteOfAdministration.unspecifiedInjection.isSpecifiedInjection)
    #expect(RouteOfAdministration.intramuscularInjection.isSpecifiedInjection)
    #expect(RouteOfAdministration.subcutaneousInjection.isSpecifiedInjection)
  }

  @Test func fixedIntervalsAndSnapshots() throws {
    let day = try LocalDate("2026-01-01")
    var plan = MedicationPlan(profileId: UUID(), name: "Test", startsOn: day)
    var template = MedicationTemplate(
      profileId: plan.profileId, name: "Test",
      dose: .init(
        directIngredients: [.init(name: "Estradiol", code: "E2", massMg: 1)], route: .sublingual))
    var item = template.makePlanDose(planId: plan.id)
    template.dose.directIngredients[0].massMg = 3
    item.recurrence = .fixedInterval
    item.anchorAt = try Instant("2026-01-01T21:00:00Z")
    item.interval = try TimeSpan("08:00:00")
    plan.doses = [item]
    #expect(try plan.occurrences(on: day).count == 1)
    let events = try plan.occurrences(on: LocalDate("2026-01-02"))
    #expect(
      try events.map(\.scheduledAt)
        == ["05", "13", "21"].map { try Instant("2026-01-02T" + $0 + ":00:00Z") })
    var skipped = MedicationLog(
      profileId: plan.profileId, date: day, status: .skipped, route: .sublingual)
    try skipped.linkSchedule(events[0])
    plan.doses[0].dose.directIngredients.removeAll()
    try skipped.validateDetails()
    #expect(skipped.plannedDose?.directIngredients.first?.massMg == 1)
    #expect(skipped.snapshot == nil)
    item.interval = try TimeSpan("00:00:59.9999999")
    #expect(!item.hasValidRecurrence)
    item.interval = try TimeSpan("3.12:00:00")
    plan.doses = [item]
    #expect(
      try plan.occurrences(on: LocalDate("2026-01-05")).first?.scheduledAt
        == Instant("2026-01-05T09:00:00Z"))
    item.weekdays = [.monday]
    #expect(!item.hasValidRecurrence)
    item.dose.medicationId = UUID()
    #expect(throws: HRTError.invalidDose) { try item.dose.validate() }
  }

  @Test func parameterFrames() throws {
    let time = Instant.now
    var p = PkParameter(
      modelId: UUID(), name: "x", shape: .vector, rows: 2,
      values: [.init(value: 1, at: time), .init(row: 1, value: 2, at: time)])
    #expect(p.isValid)
    p.values[1].at = nil
    #expect(!p.isValid)
    p.values[1] = p.values[0]
    #expect(!p.isValid)
    p.values.removeLast()
    #expect(!p.isValid)
    #expect(throws: HRTError.invalidDocument) { try BodyRegion(" ") }
  }
}
