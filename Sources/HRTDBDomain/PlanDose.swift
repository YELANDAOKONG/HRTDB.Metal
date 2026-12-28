import Foundation

public struct PlanDose: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var planId: UUID
  public var medicationId: UUID
  public var route: RouteOfAdministration
  public var quantity: Decimal
  public var unit: MedicationDoseUnit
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
    medicationId: UUID,
    route: RouteOfAdministration,
    quantity: Decimal,
    unit: MedicationDoseUnit,
    utcTime: LocalTime,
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
    self.medicationId = medicationId
    self.route = route
    self.quantity = quantity
    self.unit = unit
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
    case medicationId = "MedicationId"
    case route = "Route"
    case quantity = "Quantity"
    case unit = "Unit"
    case utcTime = "UtcTime"
    case intervalDays = "IntervalDays"
    case weekdays = "Weekdays"
    case effectiveFrom = "EffectiveFrom"
    case effectiveThrough = "EffectiveThrough"
  }
}
