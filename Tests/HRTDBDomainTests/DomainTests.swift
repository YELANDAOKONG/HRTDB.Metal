import Foundation
import HRTDBDomain
import Testing

struct MedicationPlanTests {
  @Test func inclusiveInterval() throws {
    let start = try LocalDate("2024-02-28")
    var plan = MedicationPlan(
      profileId: UUID(), name: "Plan", startsOn: start, endsOn: try LocalDate("2024-03-01"))
    let dose = PlanDose(
      planId: plan.id, medicationId: UUID(), route: .oral, quantity: 1, unit: .tablet,
      utcTime: try LocalTime("09:15:00.0000000"), intervalDays: 2, weekdays: [.friday])
    plan.doses = [dose]
    #expect(try plan.occurrences(on: start).isEmpty)
    #expect(try plan.occurrences(on: LocalDate("2024-02-29")).isEmpty)
    let occurrence = try #require(plan.occurrences(on: LocalDate("2024-03-01")).first)
    #expect(occurrence.scheduledAt.description == "2024-03-01T09:15:00.0000000Z")
    var log = MedicationLog(profileId: plan.profileId, date: start, route: .oral)
    try log.linkSchedule(occurrence)
    #expect(log.scheduledDose == 1)
    #expect(log.dose == nil)
    plan.archivedAt = .now
    #expect(try plan.occurrences(on: LocalDate("2024-03-01")).isEmpty)
  }
}
