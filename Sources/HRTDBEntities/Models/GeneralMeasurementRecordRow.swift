import Foundation
import HRTDBDomain
import SwiftData

@Model final class GeneralMeasurementRecordRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueDate: Data = Data()
  var valueTime: Data = Data()
  var valueType: Data = Data()
  var storedValue: Data = Data()
  var valueUnit: Data = Data()
  var valueNotes: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: GeneralMeasurementRecord, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueDate = try codec.encode(record.date, "date")
    valueTime = try codec.encode(record.time, "time")
    valueType = try codec.encode(record.type, "type")
    storedValue = try codec.encode(record.value, "value")
    valueUnit = try codec.encode(record.unit, "unit")
    valueNotes = try codec.encode(record.notes, "notes")
  }

  func read(_ codec: FieldCodec) throws -> GeneralMeasurementRecord {
    let record = GeneralMeasurementRecord(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      date: try codec.decode(valueDate, "date"),
      time: try codec.decode(valueTime, "time"),
      type: try codec.decode(valueType, "type"),
      value: try codec.decode(storedValue, "value"),
      unit: try codec.decode(valueUnit, "unit"),
      notes: try codec.decode(valueNotes, "notes")
    )
    return record
  }
}
