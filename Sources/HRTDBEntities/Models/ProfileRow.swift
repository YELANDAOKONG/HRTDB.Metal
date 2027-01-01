import Foundation
import HRTDBDomain
import SwiftData

@Model final class ProfileRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var valueDisplayName: Data = Data()
  var valueDateOfBirth: Data = Data()
  var valueAgab: Data = Data()
  var valueHrtType: Data = Data()
  var valueHrtStartDate: Data = Data()
  var valueHeight: Data = Data()
  var valueHeightUnit: Data = Data()
  var valueWeight: Data = Data()
  var valueWeightUnit: Data = Data()
  var valueNotes: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: Profile, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    valueDisplayName = try codec.encode(record.displayName, "displayName")
    valueDateOfBirth = try codec.encode(record.dateOfBirth, "dateOfBirth")
    valueAgab = try codec.encode(record.agab, "agab")
    valueHrtType = try codec.encode(record.hrtType, "hrtType")
    valueHrtStartDate = try codec.encode(record.hrtStartDate, "hrtStartDate")
    valueHeight = try codec.encode(record.height, "height")
    valueHeightUnit = try codec.encode(record.heightUnit, "heightUnit")
    valueWeight = try codec.encode(record.weight, "weight")
    valueWeightUnit = try codec.encode(record.weightUnit, "weightUnit")
    valueNotes = try codec.encode(record.notes, "notes")
  }

  func read(_ codec: FieldCodec) throws -> Profile {
    let record = Profile(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      displayName: try codec.decode(valueDisplayName, "displayName"),
      dateOfBirth: try codec.decode(valueDateOfBirth, "dateOfBirth"),
      agab: try codec.decode(valueAgab, "agab"),
      hrtType: try codec.decode(valueHrtType, "hrtType"),
      hrtStartDate: try codec.decode(valueHrtStartDate, "hrtStartDate"),
      height: try codec.decode(valueHeight, "height"),
      heightUnit: try codec.decode(valueHeightUnit, "heightUnit"),
      weight: try codec.decode(valueWeight, "weight"),
      weightUnit: try codec.decode(valueWeightUnit, "weightUnit"),
      notes: try codec.decode(valueNotes, "notes")
    )
    return record
  }
}
