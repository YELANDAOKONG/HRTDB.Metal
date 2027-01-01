import Foundation
import HRTDBDomain
import SwiftData

@Model final class StockEntryRow {
  var owner: InventoryLotRow?
  var position: Int = 0
  var valueId: UUID?
  var valueRecordedAt: Data = Data()
  var valueAction: Data = Data()
  var valueQuantity: Data = Data()
  var valueNotes: Data = Data()

  init() {}

  func write(_ record: StockEntry, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueId = record.id
    valueRecordedAt = try codec.encode(record.recordedAt, "recordedAt")
    valueAction = try codec.encode(record.action, "action")
    valueQuantity = try codec.encode(record.quantity, "quantity")
    valueNotes = try codec.encode(record.notes, "notes")
  }

  func read(_ codec: FieldCodec) throws -> StockEntry {
    let record = StockEntry(
      id: try required(valueId),
      recordedAt: try codec.decode(valueRecordedAt, "recordedAt"),
      action: try codec.decode(valueAction, "action"),
      quantity: try codec.decode(valueQuantity, "quantity"),
      notes: try codec.decode(valueNotes, "notes")
    )
    return record
  }
}
