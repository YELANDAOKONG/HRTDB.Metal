import Foundation

public struct Attachment: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var labReportId: UUID?
  public var medicationId: UUID?
  public var medicalEventId: UUID?
  public var journalRecordId: UUID?
  public var fileName: String
  public var contentType: String
  public var content: Data

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    labReportId: UUID? = nil,
    medicationId: UUID? = nil,
    medicalEventId: UUID? = nil,
    journalRecordId: UUID? = nil,
    fileName: String,
    contentType: String,
    content: Data
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.labReportId = labReportId
    self.medicationId = medicationId
    self.medicalEventId = medicalEventId
    self.journalRecordId = journalRecordId
    self.fileName = fileName
    self.contentType = contentType
    self.content = content
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case labReportId = "LabReportId"
    case medicationId = "MedicationId"
    case medicalEventId = "MedicalEventId"
    case journalRecordId = "JournalRecordId"
    case fileName = "FileName"
    case contentType = "ContentType"
    case content = "Content"
  }
}
