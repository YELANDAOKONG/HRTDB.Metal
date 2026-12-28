import Foundation

public struct MedicalEvent: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var type: MedicalEventType
  public var title: String
  public var date: LocalDate
  public var endDate: LocalDate?
  public var facility: String?
  public var notes: String?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    type: MedicalEventType,
    title: String,
    date: LocalDate,
    endDate: LocalDate? = nil,
    facility: String? = nil,
    notes: String? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.type = type
    self.title = title
    self.date = date
    self.endDate = endDate
    self.facility = facility
    self.notes = notes
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case type = "Type"
    case title = "Title"
    case date = "Date"
    case endDate = "EndDate"
    case facility = "Facility"
    case notes = "Notes"
  }
}
