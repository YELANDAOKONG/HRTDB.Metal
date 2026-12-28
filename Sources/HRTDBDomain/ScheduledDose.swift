import Foundation

public struct ScheduledDose: Codable, Sendable, Equatable {
  public var profileId: UUID
  public var planDoseId: UUID
  public var medicationId: UUID
  public var scheduledAt: Instant
  public var route: RouteOfAdministration
  public var quantity: Decimal
  public var unit: MedicationDoseUnit

  public init(
    profileId: UUID,
    planDoseId: UUID,
    medicationId: UUID,
    scheduledAt: Instant,
    route: RouteOfAdministration,
    quantity: Decimal,
    unit: MedicationDoseUnit
  ) {
    self.profileId = profileId
    self.planDoseId = planDoseId
    self.medicationId = medicationId
    self.scheduledAt = scheduledAt
    self.route = route
    self.quantity = quantity
    self.unit = unit
  }

  enum CodingKeys: String, CodingKey {
    case profileId = "ProfileId"
    case planDoseId = "PlanDoseId"
    case medicationId = "MedicationId"
    case scheduledAt = "ScheduledAt"
    case route = "Route"
    case quantity = "Quantity"
    case unit = "Unit"
  }
}
