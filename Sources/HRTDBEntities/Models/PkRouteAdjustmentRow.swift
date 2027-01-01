import Foundation
import HRTDBDomain
import SwiftData

@Model final class PkRouteAdjustmentRow {
  var owner: PersonalPkModelRow?
  var position: Int = 0
  var valueId: UUID?
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var valueCompoundCode: Data = Data()
  var valueRoute: Data = Data()
  var medicationLink: MedicationRow?
  var valueSource: Data = Data()
  var valueSettings: Data = Data()

  init() {}

  func write(_ record: PkRouteAdjustment, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueId = record.id
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    valueCompoundCode = try codec.encode(record.compoundCode, "compoundCode")
    valueRoute = try codec.encode(record.route, "route")
    medicationLink = try graph.find(MedicationRow.self, record.medicationId)
    valueSource = try codec.encode(record.source, "source")
    valueSettings = try codec.encode(record.settings, "settings")
  }

  func read(_ codec: FieldCodec) throws -> PkRouteAdjustment {
    let record = PkRouteAdjustment(
      id: try required(valueId),
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      modelId: try required(owner?.key),
      compoundCode: try codec.decode(valueCompoundCode, "compoundCode"),
      route: try codec.decode(valueRoute, "route"),
      medicationId: medicationLink?.key,
      source: try codec.decode(valueSource, "source"),
      settings: try codec.decode(valueSettings, "settings")
    )
    return record
  }
}
