import Foundation
import HRTDBDomain
import SwiftData

@Model final class PkParameterValueRow {
  var owner: PkParameterRow?
  var position: Int = 0
  var valueRow: Data = Data()
  var valueColumn: Data = Data()
  var storedValue: Data = Data()
  var valueAt: Data = Data()

  init() {}

  func write(_ record: PkParameterValue, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueRow = try codec.encode(record.row, "row")
    valueColumn = try codec.encode(record.column, "column")
    storedValue = try codec.encode(record.value, "value")
    valueAt = try codec.encode(record.at, "at")
  }

  func read(_ codec: FieldCodec) throws -> PkParameterValue {
    let record = PkParameterValue(
      row: try codec.decode(valueRow, "row"),
      column: try codec.decode(valueColumn, "column"),
      value: try codec.decode(storedValue, "value"),
      at: try codec.decode(valueAt, "at")
    )
    return record
  }
}
