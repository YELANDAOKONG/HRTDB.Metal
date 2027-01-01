import Foundation
import HRTDBDomain
import SwiftData

@Model final class BodyMeasurementRecordRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueDate: Data = Data()
  var valueTime: Data = Data()
  var valueHeight: Data = Data()
  var valueHeightUnit: Data = Data()
  var valueWeight: Data = Data()
  var valueWeightUnit: Data = Data()
  var valueBust: Data = Data()
  var valueBustUnit: Data = Data()
  var valueUnderbust: Data = Data()
  var valueUnderbustUnit: Data = Data()
  var valueWaist: Data = Data()
  var valueWaistUnit: Data = Data()
  var valueHips: Data = Data()
  var valueHipsUnit: Data = Data()
  var valueNotes: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: BodyMeasurementRecord, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueDate = try codec.encode(record.date, "date")
    valueTime = try codec.encode(record.time, "time")
    valueHeight = try codec.encode(record.height, "height")
    valueHeightUnit = try codec.encode(record.heightUnit, "heightUnit")
    valueWeight = try codec.encode(record.weight, "weight")
    valueWeightUnit = try codec.encode(record.weightUnit, "weightUnit")
    valueBust = try codec.encode(record.bust, "bust")
    valueBustUnit = try codec.encode(record.bustUnit, "bustUnit")
    valueUnderbust = try codec.encode(record.underbust, "underbust")
    valueUnderbustUnit = try codec.encode(record.underbustUnit, "underbustUnit")
    valueWaist = try codec.encode(record.waist, "waist")
    valueWaistUnit = try codec.encode(record.waistUnit, "waistUnit")
    valueHips = try codec.encode(record.hips, "hips")
    valueHipsUnit = try codec.encode(record.hipsUnit, "hipsUnit")
    valueNotes = try codec.encode(record.notes, "notes")
  }

  func read(_ codec: FieldCodec) throws -> BodyMeasurementRecord {
    let record = BodyMeasurementRecord(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      date: try codec.decode(valueDate, "date"),
      time: try codec.decode(valueTime, "time"),
      height: try codec.decode(valueHeight, "height"),
      heightUnit: try codec.decode(valueHeightUnit, "heightUnit"),
      weight: try codec.decode(valueWeight, "weight"),
      weightUnit: try codec.decode(valueWeightUnit, "weightUnit"),
      bust: try codec.decode(valueBust, "bust"),
      bustUnit: try codec.decode(valueBustUnit, "bustUnit"),
      underbust: try codec.decode(valueUnderbust, "underbust"),
      underbustUnit: try codec.decode(valueUnderbustUnit, "underbustUnit"),
      waist: try codec.decode(valueWaist, "waist"),
      waistUnit: try codec.decode(valueWaistUnit, "waistUnit"),
      hips: try codec.decode(valueHips, "hips"),
      hipsUnit: try codec.decode(valueHipsUnit, "hipsUnit"),
      notes: try codec.decode(valueNotes, "notes")
    )
    return record
  }
}
