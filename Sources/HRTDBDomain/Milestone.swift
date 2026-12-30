import Foundation

/// A user-defined calendar date to track for a profile, independent of journal entries.
public struct Milestone: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public let profileId: UUID
  public let name: String
  public let date: LocalDate
  public let notes: String?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    name: String,
    date: LocalDate,
    notes: String? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.name = name
    self.date = date
    self.notes = notes
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case name = "Name"
    case date = "Date"
    case notes = "Notes"
  }
}
