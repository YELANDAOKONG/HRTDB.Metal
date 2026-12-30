import Foundation

public struct PlanDose: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var planId: UUID
  public var dose: DoseDefinition
  public var recurrence: RecurrenceKind
  public var anchorAt: Instant?
  public var interval: TimeSpan?
  public var utcTime: LocalTime
  public var intervalDays: Int32
  public var weekdays: [DayOfWeek]
  public var effectiveFrom: LocalDate?
  public var effectiveThrough: LocalDate?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    planId: UUID,
    dose: DoseDefinition,
    recurrence: RecurrenceKind = .calendar,
    anchorAt: Instant? = nil,
    interval: TimeSpan? = nil,
    utcTime: LocalTime = .midnight,
    intervalDays: Int32 = 1,
    weekdays: [DayOfWeek] = [],
    effectiveFrom: LocalDate? = nil,
    effectiveThrough: LocalDate? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.planId = planId
    self.dose = dose
    self.recurrence = recurrence
    self.anchorAt = anchorAt
    self.interval = interval
    self.utcTime = utcTime
    self.intervalDays = intervalDays
    self.weekdays = weekdays
    self.effectiveFrom = effectiveFrom
    self.effectiveThrough = effectiveThrough
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case planId = "PlanId"
    case dose = "Dose"
    case recurrence = "Recurrence"
    case anchorAt = "AnchorAt"
    case interval = "Interval"
    case utcTime = "UtcTime"
    case intervalDays = "IntervalDays"
    case weekdays = "Weekdays"
    case effectiveFrom = "EffectiveFrom"
    case effectiveThrough = "EffectiveThrough"
  }
}
