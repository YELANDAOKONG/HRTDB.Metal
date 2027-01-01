import Foundation
import HRTDBDomain
import SwiftData

@Model final class PlanDoseRow {
  var owner: MedicationPlanRow?
  var position: Int = 0
  var valueId: UUID?
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var valueDose: Data = Data()
  var valueRecurrence: Data = Data()
  var valueAnchorAt: Data = Data()
  var valueInterval: Data = Data()
  var valueUtcTime: Data = Data()
  var valueIntervalDays: Data = Data()
  var valueWeekdays: Data = Data()
  var valueEffectiveFrom: Data = Data()
  var valueEffectiveThrough: Data = Data()

  init() {}

  func write(_ record: PlanDose, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueId = record.id
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    valueDose = try codec.encode(record.dose, "dose")
    valueRecurrence = try codec.encode(record.recurrence, "recurrence")
    valueAnchorAt = try codec.encode(record.anchorAt, "anchorAt")
    valueInterval = try codec.encode(record.interval, "interval")
    valueUtcTime = try codec.encode(record.utcTime, "utcTime")
    valueIntervalDays = try codec.encode(record.intervalDays, "intervalDays")
    valueWeekdays = try codec.encode(record.weekdays, "weekdays")
    valueEffectiveFrom = try codec.encode(record.effectiveFrom, "effectiveFrom")
    valueEffectiveThrough = try codec.encode(record.effectiveThrough, "effectiveThrough")
  }

  func read(_ codec: FieldCodec) throws -> PlanDose {
    let record = PlanDose(
      id: try required(valueId),
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      planId: try required(owner?.key),
      dose: try codec.decode(valueDose, "dose"),
      recurrence: try codec.decode(valueRecurrence, "recurrence"),
      anchorAt: try codec.decode(valueAnchorAt, "anchorAt"),
      interval: try codec.decode(valueInterval, "interval"),
      utcTime: try codec.decode(valueUtcTime, "utcTime"),
      intervalDays: try codec.decode(valueIntervalDays, "intervalDays"),
      weekdays: try codec.decode(valueWeekdays, "weekdays"),
      effectiveFrom: try codec.decode(valueEffectiveFrom, "effectiveFrom"),
      effectiveThrough: try codec.decode(valueEffectiveThrough, "effectiveThrough")
    )
    return record
  }
}
