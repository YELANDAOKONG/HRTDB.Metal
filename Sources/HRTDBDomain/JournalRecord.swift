import Foundation

public struct JournalRecord: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var date: LocalDate
  public var time: LocalTime?
  public var title: String?
  public var moodScore: Double?
  public var content: String?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    date: LocalDate,
    time: LocalTime? = nil,
    title: String? = nil,
    moodScore: Double? = nil,
    content: String? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.date = date
    self.time = time
    self.title = title
    self.moodScore = moodScore
    self.content = content
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case date = "Date"
    case time = "Time"
    case title = "Title"
    case moodScore = "MoodScore"
    case content = "Content"
  }
}
