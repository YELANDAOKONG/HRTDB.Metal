import Foundation

public struct PkRouteAdjustment: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var modelId: UUID
  public var compoundCode: String
  public var route: RouteOfAdministration
  public var medicationId: UUID?
  public var source: String
  public var settings: [EstimationSetting]

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    modelId: UUID,
    compoundCode: String,
    route: RouteOfAdministration,
    medicationId: UUID? = nil,
    source: String,
    settings: [EstimationSetting] = []
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.modelId = modelId
    self.compoundCode = compoundCode
    self.route = route
    self.medicationId = medicationId
    self.source = source
    self.settings = settings
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case modelId = "ModelId"
    case compoundCode = "CompoundCode"
    case route = "Route"
    case medicationId = "MedicationId"
    case source = "Source"
    case settings = "Settings"
  }

  public static func normalizeCode(_ code: String) -> String {
    switch code.normalized {
    case "BICAL": "BICA"
    case "EEN": "EN"
    default: code.normalized
    }
  }

  public var hasValidSettings: Bool {
    !compoundCode.trimmed.isEmpty && !source.trimmed.isEmpty && medicationId != .zero
      && EstimationSetting.valid(settings)
  }
}
