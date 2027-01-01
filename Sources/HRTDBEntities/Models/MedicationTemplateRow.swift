import Foundation
import HRTDBDomain
import SwiftData

@Model final class MedicationTemplateRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueName: Data = Data()
  var valueDose: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: MedicationTemplate, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueName = try codec.encode(record.name, "name")
    valueDose = try codec.encode(record.dose, "dose")
  }

  func read(_ codec: FieldCodec) throws -> MedicationTemplate {
    let record = MedicationTemplate(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      name: try codec.decode(valueName, "name"),
      dose: try codec.decode(valueDose, "dose")
    )
    return record
  }
}
