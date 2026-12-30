import Foundation

public struct ScheduledDose: Codable, Sendable, Equatable {
  public var profileId: UUID
  public var planDoseId: UUID
  public var scheduledAt: Instant
  public var dose: DoseDefinition

  public init(
    profileId: UUID,
    planDoseId: UUID,
    scheduledAt: Instant,
    dose: DoseDefinition
  ) {
    self.profileId = profileId
    self.planDoseId = planDoseId
    self.scheduledAt = scheduledAt
    self.dose = dose
  }

  enum CodingKeys: String, CodingKey {
    case profileId = "ProfileId"
    case planDoseId = "PlanDoseId"
    case scheduledAt = "ScheduledAt"
    case dose = "Dose"
  }
}
