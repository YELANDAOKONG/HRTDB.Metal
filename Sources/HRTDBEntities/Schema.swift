import Foundation
import HRTDBData
import HRTDBDomain
import SwiftData

enum StoreSchema {
  static let types: [any PersistentModel.Type] = [
    StoreManifest.self,
    UniqueLookup.self,
    ProfileRow.self,
    MedicationRow.self,
    LabMarkerRow.self,
    InventoryLotRow.self,
    MedicationPlanRow.self,
    MedicationLogRow.self,
    MedicationTemplateRow.self,
    LabReportRow.self,
    BodyMeasurementRecordRow.self,
    GeneralMeasurementRecordRow.self,
    JournalRecordRow.self,
    MilestoneRow.self,
    MedicalEventRow.self,
    SymptomDefinitionRow.self,
    SymptomRecordRow.self,
    AttachmentRow.self,
    AttachmentBody.self,
    PersonalPkModelRow.self,
    EstimationPreferenceRow.self,
    PlanDoseRow.self,
    StockEntryRow.self,
    LabItemRow.self,
    DoseEstimationInputRow.self,
    PkObservationRow.self,
    PkRouteAdjustmentRow.self,
    PkParameterRow.self,
    PkParameterValueRow.self,
  ]

  static func write(_ snapshot: DataSnapshot, to graph: WriteGraph) throws {
    let codec = FieldCodec(protection: graph.protection, address: "")
    graph.manifest.lookups = try codec.uniqueLookups(snapshot)
    try UniqueLookup.reconcile(graph.manifest.lookups, in: graph.context, writing: true)
    try graph.sync(ProfileRow.self, snapshot.profiles)
    try graph.sync(MedicationRow.self, snapshot.medications)
    try graph.sync(LabMarkerRow.self, snapshot.labMarkers)
    try graph.sync(InventoryLotRow.self, snapshot.inventoryLots)
    try graph.sync(MedicationPlanRow.self, snapshot.medicationPlans)
    try graph.sync(MedicationLogRow.self, snapshot.medicationLogs)
    try graph.sync(MedicationTemplateRow.self, snapshot.medicationTemplates)
    try graph.sync(LabReportRow.self, snapshot.labReports)
    try graph.sync(BodyMeasurementRecordRow.self, snapshot.bodyMeasurementRecords)
    try graph.sync(GeneralMeasurementRecordRow.self, snapshot.generalMeasurementRecords)
    try graph.sync(JournalRecordRow.self, snapshot.journalRecords)
    try graph.sync(MilestoneRow.self, snapshot.milestones)
    try graph.sync(MedicalEventRow.self, snapshot.medicalEvents)
    try graph.sync(SymptomDefinitionRow.self, snapshot.symptomDefinitions)
    try graph.sync(SymptomRecordRow.self, snapshot.symptomRecords)
    try graph.sync(AttachmentRow.self, snapshot.attachments)
    try graph.sync(PersonalPkModelRow.self, snapshot.personalPkModels)
    try graph.sync(EstimationPreferenceRow.self, snapshot.estimationPreferences)
  }

  static func read(_ reader: StoreReader, includeAttachments: Bool = true) throws -> DataSnapshot {
    var snapshot = DataSnapshot(generalVersion: reader.manifest.version)
    snapshot.profiles = try reader.all(ProfileRow.self)
    snapshot.medications = try reader.all(MedicationRow.self)
    snapshot.labMarkers = try reader.all(LabMarkerRow.self)
    snapshot.inventoryLots = try reader.all(InventoryLotRow.self)
    snapshot.medicationPlans = try reader.all(MedicationPlanRow.self)
    snapshot.medicationLogs = try reader.all(MedicationLogRow.self)
    snapshot.medicationTemplates = try reader.all(MedicationTemplateRow.self)
    snapshot.labReports = try reader.all(LabReportRow.self)
    snapshot.bodyMeasurementRecords = try reader.all(BodyMeasurementRecordRow.self)
    snapshot.generalMeasurementRecords = try reader.all(GeneralMeasurementRecordRow.self)
    snapshot.journalRecords = try reader.all(JournalRecordRow.self)
    snapshot.milestones = try reader.all(MilestoneRow.self)
    snapshot.medicalEvents = try reader.all(MedicalEventRow.self)
    snapshot.symptomDefinitions = try reader.all(SymptomDefinitionRow.self)
    snapshot.symptomRecords = try reader.all(SymptomRecordRow.self)
    if includeAttachments {
      snapshot.attachments = try reader.all(AttachmentRow.self)
    } else {
      _ = try reader.attachmentMetadata()
    }
    snapshot.personalPkModels = try reader.all(PersonalPkModelRow.self)
    snapshot.estimationPreferences = try reader.all(EstimationPreferenceRow.self)
    try snapshot.validate()
    let codec = FieldCodec(protection: reader.protection, address: "")
    let tokens = try codec.uniqueLookups(snapshot)
    guard tokens == reader.manifest.lookups else { throw HRTError.invalidDocument }
    try UniqueLookup.reconcile(tokens, in: reader.context, writing: false)
    return snapshot
  }
}
