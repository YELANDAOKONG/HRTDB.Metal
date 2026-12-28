import Foundation

public struct PkObservation: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var modelId: UUID
  public var labItemId: UUID
  public var collectedAt: Instant
  public var observed: Decimal
  public var predicted: Decimal
  public var unit: String

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    modelId: UUID,
    labItemId: UUID,
    collectedAt: Instant,
    observed: Decimal,
    predicted: Decimal,
    unit: String
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.modelId = modelId
    self.labItemId = labItemId
    self.collectedAt = collectedAt
    self.observed = observed
    self.predicted = predicted
    self.unit = unit
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case modelId = "ModelId"
    case labItemId = "LabItemId"
    case collectedAt = "CollectedAt"
    case observed = "Observed"
    case predicted = "Predicted"
    case unit = "Unit"
  }
}
extension PkObservation { public var residual: Decimal { observed - predicted } }
