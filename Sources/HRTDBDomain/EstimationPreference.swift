import Foundation

public struct EstimationPreference: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var targetId: String
  public var algorithmId: String
  public var parameterSetId: String
  public var personalPkModelId: UUID?
  public var markerId: UUID?
  public var calibrationMethodId: String
  public var settings: [EstimationSetting]

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    targetId: String,
    algorithmId: String,
    parameterSetId: String,
    personalPkModelId: UUID? = nil,
    markerId: UUID? = nil,
    calibrationMethodId: String,
    settings: [EstimationSetting] = []
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.targetId = targetId
    self.algorithmId = algorithmId
    self.parameterSetId = parameterSetId
    self.personalPkModelId = personalPkModelId
    self.markerId = markerId
    self.calibrationMethodId = calibrationMethodId
    self.settings = settings
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case targetId = "TargetId"
    case algorithmId = "AlgorithmId"
    case parameterSetId = "ParameterSetId"
    case personalPkModelId = "PersonalPkModelId"
    case markerId = "MarkerId"
    case calibrationMethodId = "CalibrationMethodId"
    case settings = "Settings"
  }

  public var hasValidSettings: Bool {
    [targetId, algorithmId, parameterSetId, calibrationMethodId].allSatisfy { !$0.trimmed.isEmpty }
      && markerId != .zero && personalPkModelId != .zero && EstimationSetting.valid(settings)
  }

  public func matches(_ selected: PersonalPkModel?) -> Bool {
    guard let selected else { return personalPkModelId == nil }
    return personalPkModelId == selected.id && profileId == selected.profileId
      && targetId == selected.targetId && algorithmId == selected.algorithmId
      && parameterSetId == selected.parameterSetId
      && (archivedAt != nil || selected.archivedAt == nil)
  }
}
