import Foundation

public struct SymptomRecord: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var symptomDefinitionId: UUID
  public var journalRecordId: UUID?
  public var startedAt: Instant
  public var endedAt: Instant?
  public var severity: Int32?
  public var notes: String?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    symptomDefinitionId: UUID,
    journalRecordId: UUID? = nil,
    startedAt: Instant,
    endedAt: Instant? = nil,
    severity: Int32? = nil,
    notes: String? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.symptomDefinitionId = symptomDefinitionId
    self.journalRecordId = journalRecordId
    self.startedAt = startedAt
    self.endedAt = endedAt
    self.severity = severity
    self.notes = notes
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case symptomDefinitionId = "SymptomDefinitionId"
    case journalRecordId = "JournalRecordId"
    case startedAt = "StartedAt"
    case endedAt = "EndedAt"
    case severity = "Severity"
    case notes = "Notes"
  }
}
