import Foundation
import HRTDBDomain
import SwiftData

@Model final class MilestoneRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueName: Data = Data()
  var valueDate: Data = Data()
  var valueNotes: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: Milestone, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueName = try codec.encode(record.name, "name")
    valueDate = try codec.encode(record.date, "date")
    valueNotes = try codec.encode(record.notes, "notes")
  }

  func read(_ codec: FieldCodec) throws -> Milestone {
    let record = Milestone(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      name: try codec.decode(valueName, "name"),
      date: try codec.decode(valueDate, "date"),
      notes: try codec.decode(valueNotes, "notes")
    )
    return record
  }
}
