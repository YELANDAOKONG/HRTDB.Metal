import Foundation
import HRTDBDomain
import SwiftData

@Model final class JournalRecordRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueDate: Data = Data()
  var valueTime: Data = Data()
  var valueTitle: Data = Data()
  var valueMoodScore: Data = Data()
  var valueContent: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: JournalRecord, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueDate = try codec.encode(record.date, "date")
    valueTime = try codec.encode(record.time, "time")
    valueTitle = try codec.encode(record.title, "title")
    valueMoodScore = try codec.encode(record.moodScore, "moodScore")
    valueContent = try codec.encode(record.content, "content")
  }

  func read(_ codec: FieldCodec) throws -> JournalRecord {
    let record = JournalRecord(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      date: try codec.decode(valueDate, "date"),
      time: try codec.decode(valueTime, "time"),
      title: try codec.decode(valueTitle, "title"),
      moodScore: try codec.decode(valueMoodScore, "moodScore"),
      content: try codec.decode(valueContent, "content")
    )
    return record
  }
}
