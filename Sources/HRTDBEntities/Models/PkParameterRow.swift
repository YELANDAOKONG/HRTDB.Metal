import Foundation
import HRTDBDomain
import SwiftData

@Model final class PkParameterRow {
  var owner: PersonalPkModelRow?
  var position: Int = 0
  var valueId: UUID?
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var valueName: Data = Data()
  var valueUnit: Data = Data()
  var valueShape: Data = Data()
  var valueRows: Data = Data()
  var valueColumns: Data = Data()
  @Relationship(deleteRule: .cascade, inverse: \PkParameterValueRow.owner) var values:
    [PkParameterValueRow] = []

  init() {}

  func write(_ record: PkParameter, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueId = record.id
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    valueName = try codec.encode(record.name, "name")
    valueUnit = try codec.encode(record.unit, "unit")
    valueShape = try codec.encode(record.shape, "shape")
    valueRows = try codec.encode(record.rows, "rows")
    valueColumns = try codec.encode(record.columns, "columns")
    for old in values { graph.context.delete(old) }
    values = try record.values.enumerated().map { offset, item in
      let child = PkParameterValueRow()
      graph.context.insert(child)
      child.position = offset
      try child.write(item, codec.child("values", offset), graph)
      return child
    }
  }

  func read(_ codec: FieldCodec) throws -> PkParameter {
    let record = PkParameter(
      id: try required(valueId),
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      modelId: try required(owner?.key),
      name: try codec.decode(valueName, "name"),
      unit: try codec.decode(valueUnit, "unit"),
      shape: try codec.decode(valueShape, "shape"),
      rows: try codec.decode(valueRows, "rows"),
      columns: try codec.decode(valueColumns, "columns"),
      values: try values.sorted { $0.position < $1.position }.map {
        try $0.read(codec.child("values", $0.position))
      }
    )
    return record
  }
}
