import Foundation

public struct PersonalPkModel: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var targetId: String
  public var algorithmId: String
  public var parameterSetId: String
  public var seriesId: UUID
  public var modelName: String
  public var modelVersion: String
  public var revision: Int32
  public var markerId: UUID?
  public var fitMethod: String?
  public var fittedAt: Instant?
  public var notes: String?
  public var routeAdjustments: [PkRouteAdjustment]
  public var parameters: [PkParameter]
  public var observations: [PkObservation]

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    targetId: String,
    algorithmId: String,
    parameterSetId: String,
    seriesId: UUID = UUID(),
    modelName: String,
    modelVersion: String,
    revision: Int32 = 1,
    markerId: UUID? = nil,
    fitMethod: String? = nil,
    fittedAt: Instant? = nil,
    notes: String? = nil,
    routeAdjustments: [PkRouteAdjustment] = [],
    parameters: [PkParameter] = [],
    observations: [PkObservation] = []
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.targetId = targetId
    self.algorithmId = algorithmId
    self.parameterSetId = parameterSetId
    self.seriesId = seriesId
    self.modelName = modelName
    self.modelVersion = modelVersion
    self.revision = revision
    self.markerId = markerId
    self.fitMethod = fitMethod
    self.fittedAt = fittedAt
    self.notes = notes
    self.routeAdjustments = routeAdjustments
    self.parameters = parameters
    self.observations = observations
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
    case seriesId = "SeriesId"
    case modelName = "ModelName"
    case modelVersion = "ModelVersion"
    case revision = "Revision"
    case markerId = "MarkerId"
    case fitMethod = "FitMethod"
    case fittedAt = "FittedAt"
    case notes = "Notes"
    case routeAdjustments = "RouteAdjustments"
    case parameters = "Parameters"
    case observations = "Observations"
  }

  public var hasValidDefinition: Bool {
    !targetId.trimmed.isEmpty && !algorithmId.trimmed.isEmpty && seriesId != .zero && revision > 0
      && !modelName.trimmed.isEmpty && !modelVersion.trimmed.isEmpty
      && !parameterSetId.trimmed.isEmpty && markerId != .zero
      && (fittedAt == nil ? fitMethod == nil : fitMethod?.trimmed.isEmpty == false)
      && (observations.isEmpty || (markerId != nil && fittedAt != nil))
  }

}
