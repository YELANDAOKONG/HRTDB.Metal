import Foundation

public struct PkParameter: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var modelId: UUID
  public var name: String
  public var value: Decimal
  public var unit: String

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    modelId: UUID,
    name: String,
    value: Decimal,
    unit: String
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.modelId = modelId
    self.name = name
    self.value = value
    self.unit = unit
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case modelId = "ModelId"
    case name = "Name"
    case value = "Value"
    case unit = "Unit"
  }
}
