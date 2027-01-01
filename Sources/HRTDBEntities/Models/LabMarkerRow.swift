import Foundation
import HRTDBDomain
import SwiftData

@Model final class LabMarkerRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueCode: Data = Data()
  var valueDisplayName: Data = Data()
  var valueDefaultUnit: Data = Data()
  var valueCustomUnit: Data = Data()
  var valueCategory: Data = Data()
  var valueIsBuiltIn: Data = Data()
  #Index<LabMarkerRow>([\.lookup])
  var lookup: Data?

  init(key: UUID) { self.key = key }

  func write(_ record: LabMarker, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueCode = try codec.encode(record.code, "code")
    valueDisplayName = try codec.encode(record.displayName, "displayName")
    valueDefaultUnit = try codec.encode(record.defaultUnit, "defaultUnit")
    valueCustomUnit = try codec.encode(record.customUnit, "customUnit")
    valueCategory = try codec.encode(record.category, "category")
    valueIsBuiltIn = try codec.encode(record.isBuiltIn, "isBuiltIn")
    lookup = try codec.lookup(record)
  }

  func read(_ codec: FieldCodec) throws -> LabMarker {
    let record = LabMarker(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: profileLink?.key,
      code: try codec.decode(valueCode, "code"),
      displayName: try codec.decode(valueDisplayName, "displayName"),
      defaultUnit: try codec.decode(valueDefaultUnit, "defaultUnit"),
      customUnit: try codec.decode(valueCustomUnit, "customUnit"),
      category: try codec.decode(valueCategory, "category"),
      isBuiltIn: try codec.decode(valueIsBuiltIn, "isBuiltIn")
    )
    guard try lookup == codec.lookup(record) else { throw HRTError.invalidDocument }
    return record
  }
}
