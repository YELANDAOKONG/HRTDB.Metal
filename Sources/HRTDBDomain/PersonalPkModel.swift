import Foundation

public struct PersonalPkModel: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var modelName: String
  public var modelVersion: String
  public var revision: Int32
  public var medicationId: UUID
  public var route: RouteOfAdministration
  public var markerId: UUID
  public var fitMethod: String?
  public var fittedAt: Instant?
  public var notes: String?
  public var parameters: [PkParameter]
  public var observations: [PkObservation]

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    modelName: String,
    modelVersion: String,
    revision: Int32 = 1,
    medicationId: UUID,
    route: RouteOfAdministration,
    markerId: UUID,
    fitMethod: String? = nil,
    fittedAt: Instant? = nil,
    notes: String? = nil,
    parameters: [PkParameter] = [],
    observations: [PkObservation] = []
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.modelName = modelName
    self.modelVersion = modelVersion
    self.revision = revision
    self.medicationId = medicationId
    self.route = route
    self.markerId = markerId
    self.fitMethod = fitMethod
    self.fittedAt = fittedAt
    self.notes = notes
    self.parameters = parameters
    self.observations = observations
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case modelName = "ModelName"
    case modelVersion = "ModelVersion"
    case revision = "Revision"
    case medicationId = "MedicationId"
    case route = "Route"
    case markerId = "MarkerId"
    case fitMethod = "FitMethod"
    case fittedAt = "FittedAt"
    case notes = "Notes"
    case parameters = "Parameters"
    case observations = "Observations"
  }
}
