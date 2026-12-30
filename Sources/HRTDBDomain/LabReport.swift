import Foundation

public struct LabReport: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var collectionDate: LocalDate
  public var collectionTime: LocalTime?
  public var reportDate: LocalDate?
  public var reportTime: LocalTime?
  public var specimen: String?
  public var sourceKind: RecordSourceKind?
  public var otherSource: String?
  public var location: String?
  public var assayMethod: String?
  public var sourceText: String?
  public var sourceApp: String?
  public var externalId: String?
  public var laboratory: String?
  public var notes: String?
  public var items: [LabItem]

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    collectionDate: LocalDate,
    collectionTime: LocalTime? = nil,
    reportDate: LocalDate? = nil,
    reportTime: LocalTime? = nil,
    specimen: String? = nil,
    sourceKind: RecordSourceKind? = nil,
    otherSource: String? = nil,
    location: String? = nil,
    assayMethod: String? = nil,
    sourceText: String? = nil,
    sourceApp: String? = nil,
    externalId: String? = nil,
    laboratory: String? = nil,
    notes: String? = nil,
    items: [LabItem] = []
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.collectionDate = collectionDate
    self.collectionTime = collectionTime
    self.reportDate = reportDate
    self.reportTime = reportTime
    self.specimen = specimen
    self.sourceKind = sourceKind
    self.otherSource = otherSource
    self.location = location
    self.assayMethod = assayMethod
    self.sourceText = sourceText
    self.sourceApp = sourceApp
    self.externalId = externalId
    self.laboratory = laboratory
    self.notes = notes
    self.items = items
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case collectionDate = "CollectionDate"
    case collectionTime = "CollectionTime"
    case reportDate = "ReportDate"
    case reportTime = "ReportTime"
    case specimen = "Specimen"
    case sourceKind = "SourceKind"
    case otherSource = "OtherSource"
    case location = "Location"
    case assayMethod = "AssayMethod"
    case sourceText = "SourceText"
    case sourceApp = "SourceApp"
    case externalId = "ExternalId"
    case laboratory = "Laboratory"
    case notes = "Notes"
    case items = "Items"
  }
}
