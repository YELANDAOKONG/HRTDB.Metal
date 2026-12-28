import Foundation

public struct MedicationPlan: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var name: String
  public var startsOn: LocalDate
  public var endsOn: LocalDate?
  public var doses: [PlanDose]

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    name: String,
    startsOn: LocalDate,
    endsOn: LocalDate? = nil,
    doses: [PlanDose] = []
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.name = name
    self.startsOn = startsOn
    self.endsOn = endsOn
    self.doses = doses
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case name = "Name"
    case startsOn = "StartsOn"
    case endsOn = "EndsOn"
    case doses = "Doses"
  }
}
extension MedicationPlan {
  public func occurrences(on day: LocalDate) throws -> [ScheduledDose] {
    guard archivedAt == nil, day >= startsOn, day <= endsOn ?? day else { return [] }
    return try doses.sorted { $0.utcTime < $1.utcTime }.compactMap { dose in
      guard dose.archivedAt == nil else { return nil }
      guard dose.intervalDays > 0 else { throw HRTError.invalidDose }
      let anchor = dose.effectiveFrom ?? startsOn
      guard day >= anchor, day <= dose.effectiveThrough ?? day,
        (day.dayNumber - anchor.dayNumber) % Int(dose.intervalDays) == 0,
        dose.weekdays.isEmpty || dose.weekdays.contains(day.weekday)
      else { return nil }
      return ScheduledDose(
        profileId: profileId, planDoseId: dose.id, medicationId: dose.medicationId,
        scheduledAt: .init(date: day, time: dose.utcTime), route: dose.route,
        quantity: dose.quantity, unit: dose.unit)
    }
  }
}
