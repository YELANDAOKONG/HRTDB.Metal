import Foundation
import HRTDBDomain
import SwiftData

@Model final class SymptomRecordRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var symptomDefinitionLink: SymptomDefinitionRow?
  var journalRecordLink: JournalRecordRow?
  var valueStartedAt: Data = Data()
  var valueEndedAt: Data = Data()
  var valueSeverity: Data = Data()
  var valueNotes: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: SymptomRecord, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    symptomDefinitionLink = try graph.find(SymptomDefinitionRow.self, record.symptomDefinitionId)
    journalRecordLink = try graph.find(JournalRecordRow.self, record.journalRecordId)
    valueStartedAt = try codec.encode(record.startedAt, "startedAt")
    valueEndedAt = try codec.encode(record.endedAt, "endedAt")
    valueSeverity = try codec.encode(record.severity, "severity")
    valueNotes = try codec.encode(record.notes, "notes")
  }

  func read(_ codec: FieldCodec) throws -> SymptomRecord {
    let record = SymptomRecord(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      symptomDefinitionId: try required(symptomDefinitionLink?.key),
      journalRecordId: journalRecordLink?.key,
      startedAt: try codec.decode(valueStartedAt, "startedAt"),
      endedAt: try codec.decode(valueEndedAt, "endedAt"),
      severity: try codec.decode(valueSeverity, "severity"),
      notes: try codec.decode(valueNotes, "notes")
    )
    return record
  }
}
