import Foundation
import HRTDBDomain
import SwiftData

@Model final class SymptomDefinitionRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueName: Data = Data()
  var valueDescription: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: SymptomDefinition, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueName = try codec.encode(record.name, "name")
    valueDescription = try codec.encode(record.description, "description")
  }

  func read(_ codec: FieldCodec) throws -> SymptomDefinition {
    let record = SymptomDefinition(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      name: try codec.decode(valueName, "name"),
      description: try codec.decode(valueDescription, "description")
    )
    return record
  }
}
