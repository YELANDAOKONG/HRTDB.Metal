import Foundation
import HRTDBDomain
import SwiftData

@Model final class MedicalEventRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueType: Data = Data()
  var valueTitle: Data = Data()
  var valueDate: Data = Data()
  var valueEndDate: Data = Data()
  var valueFacility: Data = Data()
  var valueNotes: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: MedicalEvent, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueType = try codec.encode(record.type, "type")
    valueTitle = try codec.encode(record.title, "title")
    valueDate = try codec.encode(record.date, "date")
    valueEndDate = try codec.encode(record.endDate, "endDate")
    valueFacility = try codec.encode(record.facility, "facility")
    valueNotes = try codec.encode(record.notes, "notes")
  }

  func read(_ codec: FieldCodec) throws -> MedicalEvent {
    let record = MedicalEvent(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      type: try codec.decode(valueType, "type"),
      title: try codec.decode(valueTitle, "title"),
      date: try codec.decode(valueDate, "date"),
      endDate: try codec.decode(valueEndDate, "endDate"),
      facility: try codec.decode(valueFacility, "facility"),
      notes: try codec.decode(valueNotes, "notes")
    )
    return record
  }
}
