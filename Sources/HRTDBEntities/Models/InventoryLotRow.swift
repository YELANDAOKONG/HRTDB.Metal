import Foundation
import HRTDBDomain
import SwiftData

@Model final class InventoryLotRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var medicationLink: MedicationRow?
  var valueBatchNumber: Data = Data()
  var valueExpiresOn: Data = Data()
  var valueOpenedOn: Data = Data()
  var valueUnit: Data = Data()
  var valueLowStockThreshold: Data = Data()
  @Relationship(deleteRule: .cascade, inverse: \StockEntryRow.owner) var entries: [StockEntryRow] =
    []

  init(key: UUID) { self.key = key }

  func write(_ record: InventoryLot, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    medicationLink = try graph.find(MedicationRow.self, record.medicationId)
    valueBatchNumber = try codec.encode(record.batchNumber, "batchNumber")
    valueExpiresOn = try codec.encode(record.expiresOn, "expiresOn")
    valueOpenedOn = try codec.encode(record.openedOn, "openedOn")
    valueUnit = try codec.encode(record.unit, "unit")
    valueLowStockThreshold = try codec.encode(record.lowStockThreshold, "lowStockThreshold")
    for old in entries { graph.context.delete(old) }
    entries = try record.entries.enumerated().map { offset, item in
      let child = StockEntryRow()
      graph.context.insert(child)
      child.position = offset
      try child.write(item, codec.child("entries", offset), graph)
      return child
    }
  }

  func read(_ codec: FieldCodec) throws -> InventoryLot {
    let record = InventoryLot(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      medicationId: try required(medicationLink?.key),
      batchNumber: try codec.decode(valueBatchNumber, "batchNumber"),
      expiresOn: try codec.decode(valueExpiresOn, "expiresOn"),
      openedOn: try codec.decode(valueOpenedOn, "openedOn"),
      unit: try codec.decode(valueUnit, "unit"),
      lowStockThreshold: try codec.decode(valueLowStockThreshold, "lowStockThreshold"),
      entries: try entries.sorted { $0.position < $1.position }.map {
        try $0.read(codec.child("entries", $0.position))
      }
    )
    return record
  }
}
