import Foundation
import HRTDBDomain
import SwiftData

@Model final class MedicationLogRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var medicationLink: MedicationRow?
  var inventoryLotLink: InventoryLotRow?
  var day: String = ""
  var valueTime: Data = Data()
  var valueIsTimestampEstimated: Data = Data()
  var valueEventType: Data = Data()
  var valueStartEventId: UUID?
  var valueAdministration: Data = Data()
  var valueBodyWeightKg: Data = Data()
  @Relationship(deleteRule: .cascade, inverse: \DoseEstimationInputRow.owner) var estimationInputs:
    [DoseEstimationInputRow] = []
  var valueStatus: Data = Data()
  var valuePlanDoseId: UUID?
  var valueScheduledAt: Data = Data()
  var valueDeferredUntil: Data = Data()
  var valuePlannedDose: Data = Data()
  var valueSnapshot: Data = Data()
  var valueSourceApp: Data = Data()
  var valueExternalId: Data = Data()
  var valueDose: Data = Data()
  var valueDoseUnit: Data = Data()
  var valueIsDoseEstimated: Data = Data()
  var valueIsDoseUnknown: Data = Data()
  var valueRoute: Data = Data()
  var valueNotes: Data = Data()
  #Index<MedicationLogRow>([\.day], [\.lookup])
  var lookup: Data?

  init(key: UUID) { self.key = key }

  func write(_ record: MedicationLog, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    medicationLink = try graph.find(MedicationRow.self, record.medicationId)
    inventoryLotLink = try graph.find(InventoryLotRow.self, record.inventoryLotId)
    day = record.date.description
    valueTime = try codec.encode(record.time, "time")
    valueIsTimestampEstimated = try codec.encode(
      record.isTimestampEstimated, "isTimestampEstimated")
    valueEventType = try codec.encode(record.eventType, "eventType")
    valueStartEventId = record.startEventId
    valueAdministration = try codec.encode(record.administration, "administration")
    valueBodyWeightKg = try codec.encode(record.bodyWeightKg, "bodyWeightKg")
    for old in estimationInputs { graph.context.delete(old) }
    estimationInputs = try record.estimationInputs.enumerated().map { offset, item in
      let child = DoseEstimationInputRow()
      graph.context.insert(child)
      child.position = offset
      try child.write(item, codec.child("estimationInputs", offset), graph)
      return child
    }
    valueStatus = try codec.encode(record.status, "status")
    valuePlanDoseId = record.planDoseId
    valueScheduledAt = try codec.encode(record.scheduledAt, "scheduledAt")
    valueDeferredUntil = try codec.encode(record.deferredUntil, "deferredUntil")
    valuePlannedDose = try codec.encode(record.plannedDose, "plannedDose")
    valueSnapshot = try codec.encode(record.snapshot, "snapshot")
    valueSourceApp = try codec.encode(record.sourceApp, "sourceApp")
    valueExternalId = try codec.encode(record.externalId, "externalId")
    valueDose = try codec.encode(record.dose, "dose")
    valueDoseUnit = try codec.encode(record.doseUnit, "doseUnit")
    valueIsDoseEstimated = try codec.encode(record.isDoseEstimated, "isDoseEstimated")
    valueIsDoseUnknown = try codec.encode(record.isDoseUnknown, "isDoseUnknown")
    valueRoute = try codec.encode(record.route, "route")
    valueNotes = try codec.encode(record.notes, "notes")
    lookup = try codec.lookup(record)
  }

  func read(_ codec: FieldCodec) throws -> MedicationLog {
    let record = MedicationLog(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      medicationId: medicationLink?.key,
      inventoryLotId: inventoryLotLink?.key,
      date: try LocalDate(day),
      time: try codec.decode(valueTime, "time"),
      isTimestampEstimated: try codec.decode(valueIsTimestampEstimated, "isTimestampEstimated"),
      eventType: try codec.decode(valueEventType, "eventType"),
      startEventId: valueStartEventId,
      administration: try codec.decode(valueAdministration, "administration"),
      bodyWeightKg: try codec.decode(valueBodyWeightKg, "bodyWeightKg"),
      estimationInputs: try estimationInputs.sorted { $0.position < $1.position }.map {
        try $0.read(codec.child("estimationInputs", $0.position))
      },
      status: try codec.decode(valueStatus, "status"),
      planDoseId: valuePlanDoseId,
      scheduledAt: try codec.decode(valueScheduledAt, "scheduledAt"),
      deferredUntil: try codec.decode(valueDeferredUntil, "deferredUntil"),
      plannedDose: try codec.decode(valuePlannedDose, "plannedDose"),
      snapshot: try codec.decode(valueSnapshot, "snapshot"),
      sourceApp: try codec.decode(valueSourceApp, "sourceApp"),
      externalId: try codec.decode(valueExternalId, "externalId"),
      dose: try codec.decode(valueDose, "dose"),
      doseUnit: try codec.decode(valueDoseUnit, "doseUnit"),
      isDoseEstimated: try codec.decode(valueIsDoseEstimated, "isDoseEstimated"),
      isDoseUnknown: try codec.decode(valueIsDoseUnknown, "isDoseUnknown"),
      route: try codec.decode(valueRoute, "route"),
      notes: try codec.decode(valueNotes, "notes")
    )
    guard try lookup == codec.lookup(record) else { throw HRTError.invalidDocument }
    return record
  }
}
