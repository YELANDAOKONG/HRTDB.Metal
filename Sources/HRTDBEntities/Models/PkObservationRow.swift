import Foundation
import HRTDBDomain
import SwiftData

@Model final class PkObservationRow {
  var owner: PersonalPkModelRow?
  var position: Int = 0
  var valueId: UUID?
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var valueLabItemId: UUID?
  var valueCollectedAt: Data = Data()
  var valueObserved: Data = Data()
  var valuePredicted: Data = Data()
  var valueUnit: Data = Data()

  init() {}

  func write(_ record: PkObservation, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueId = record.id
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    valueLabItemId = record.labItemId
    valueCollectedAt = try codec.encode(record.collectedAt, "collectedAt")
    valueObserved = try codec.encode(record.observed, "observed")
    valuePredicted = try codec.encode(record.predicted, "predicted")
    valueUnit = try codec.encode(record.unit, "unit")
  }

  func read(_ codec: FieldCodec) throws -> PkObservation {
    let record = PkObservation(
      id: try required(valueId),
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      modelId: try required(owner?.key),
      labItemId: try required(valueLabItemId),
      collectedAt: try codec.decode(valueCollectedAt, "collectedAt"),
      observed: try codec.decode(valueObserved, "observed"),
      predicted: try codec.decode(valuePredicted, "predicted"),
      unit: try codec.decode(valueUnit, "unit")
    )
    return record
  }
}
