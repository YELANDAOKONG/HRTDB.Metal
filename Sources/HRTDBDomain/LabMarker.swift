import Foundation

public struct LabMarker: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID?
  public var code: String
  public var displayName: String
  public var defaultUnit: LabUnit?
  public var customUnit: String?
  public var category: LabMarkerCategory
  public var isBuiltIn: Bool

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID? = nil,
    code: String,
    displayName: String,
    defaultUnit: LabUnit? = nil,
    customUnit: String? = nil,
    category: LabMarkerCategory,
    isBuiltIn: Bool = false
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.code = code
    self.displayName = displayName
    self.defaultUnit = defaultUnit
    self.customUnit = customUnit
    self.category = category
    self.isBuiltIn = isBuiltIn
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case code = "Code"
    case displayName = "DisplayName"
    case defaultUnit = "DefaultUnit"
    case customUnit = "CustomUnit"
    case category = "Category"
    case isBuiltIn = "IsBuiltIn"
  }
}
