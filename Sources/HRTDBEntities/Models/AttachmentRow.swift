import Foundation
import HRTDBDomain
import SwiftData

@Model final class AttachmentRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var labReportLink: LabReportRow?
  var medicationLink: MedicationRow?
  var medicalEventLink: MedicalEventRow?
  var journalRecordLink: JournalRecordRow?
  var valueFileName: Data = Data()
  var valueContentType: Data = Data()
  var byteCount: Int = 0
  @Relationship(deleteRule: .cascade) var body: AttachmentBody?

  init(key: UUID) { self.key = key }

  func write(_ record: Attachment, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    labReportLink = try graph.find(LabReportRow.self, record.labReportId)
    medicationLink = try graph.find(MedicationRow.self, record.medicationId)
    medicalEventLink = try graph.find(MedicalEventRow.self, record.medicalEventId)
    journalRecordLink = try graph.find(JournalRecordRow.self, record.journalRecordId)
    valueFileName = try codec.encode(record.fileName, "fileName")
    valueContentType = try codec.encode(record.contentType, "contentType")
    byteCount = record.content.count
    let bytes = try codec.seal(record.content, "content")
    if let body {
      body.bytes = bytes
    } else {
      body = AttachmentBody(bytes)
    }
  }

  func metadata(_ codec: FieldCodec) throws -> AttachmentMetadata {
    AttachmentMetadata(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      labReportId: labReportLink?.key,
      medicationId: medicationLink?.key,
      medicalEventId: medicalEventLink?.key,
      journalRecordId: journalRecordLink?.key,
      fileName: try codec.decode(valueFileName, "fileName"),
      contentType: try codec.decode(valueContentType, "contentType"),
      byteCount: byteCount
    )
  }

  func read(_ codec: FieldCodec) throws -> Attachment {
    let info = try metadata(codec)
    let content = try codec.open(required(body?.bytes), "content")
    guard content.count == info.byteCount else { throw HRTError.invalidDocument }
    return Attachment(
      id: key, createdAt: info.createdAt, updatedAt: info.updatedAt, archivedAt: info.archivedAt,
      labReportId: info.labReportId, medicationId: info.medicationId,
      medicalEventId: info.medicalEventId, journalRecordId: info.journalRecordId,
      fileName: info.fileName, contentType: info.contentType, content: content)
  }
}
