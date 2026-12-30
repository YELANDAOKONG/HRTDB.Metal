import Foundation
import HRTDBDomain

public struct DataSnapshot: Codable, Sendable, Equatable {
  public var generalVersion: GeneralVersion
  public var profiles: [Profile]
  public var medications: [Medication]
  public var medicationLogs: [MedicationLog]
  public var medicationTemplates: [MedicationTemplate]
  public var medicationPlans: [MedicationPlan]
  public var inventoryLots: [InventoryLot]
  public var labMarkers: [LabMarker]
  public var labReports: [LabReport]
  public var bodyMeasurementRecords: [BodyMeasurementRecord]
  public var generalMeasurementRecords: [GeneralMeasurementRecord]
  public var journalRecords: [JournalRecord]
  public var milestones: [Milestone]
  public var medicalEvents: [MedicalEvent]
  public var symptomDefinitions: [SymptomDefinition]
  public var symptomRecords: [SymptomRecord]
  public var attachments: [Attachment]
  public var estimationPreferences: [EstimationPreference]
  public var personalPkModels: [PersonalPkModel]

  public init(
    generalVersion: GeneralVersion = .init(),
    profiles: [Profile] = [],
    medications: [Medication] = [],
    medicationLogs: [MedicationLog] = [],
    medicationTemplates: [MedicationTemplate] = [],
    medicationPlans: [MedicationPlan] = [],
    inventoryLots: [InventoryLot] = [],
    labMarkers: [LabMarker] = [],
    labReports: [LabReport] = [],
    bodyMeasurementRecords: [BodyMeasurementRecord] = [],
    generalMeasurementRecords: [GeneralMeasurementRecord] = [],
    journalRecords: [JournalRecord] = [],
    milestones: [Milestone] = [],
    medicalEvents: [MedicalEvent] = [],
    symptomDefinitions: [SymptomDefinition] = [],
    symptomRecords: [SymptomRecord] = [],
    attachments: [Attachment] = [],
    estimationPreferences: [EstimationPreference] = [],
    personalPkModels: [PersonalPkModel] = []
  ) {
    self.generalVersion = generalVersion
    self.profiles = profiles
    self.medications = medications
    self.medicationLogs = medicationLogs
    self.medicationTemplates = medicationTemplates
    self.medicationPlans = medicationPlans
    self.inventoryLots = inventoryLots
    self.labMarkers = labMarkers
    self.labReports = labReports
    self.bodyMeasurementRecords = bodyMeasurementRecords
    self.generalMeasurementRecords = generalMeasurementRecords
    self.journalRecords = journalRecords
    self.milestones = milestones
    self.medicalEvents = medicalEvents
    self.symptomDefinitions = symptomDefinitions
    self.symptomRecords = symptomRecords
    self.attachments = attachments
    self.estimationPreferences = estimationPreferences
    self.personalPkModels = personalPkModels
  }

  enum CodingKeys: String, CodingKey {
    case generalVersion = "GeneralVersion"
    case profiles = "Profiles"
    case medications = "Medications"
    case medicationLogs = "MedicationLogs"
    case medicationTemplates = "MedicationTemplates"
    case medicationPlans = "MedicationPlans"
    case inventoryLots = "InventoryLots"
    case labMarkers = "LabMarkers"
    case labReports = "LabReports"
    case bodyMeasurementRecords = "BodyMeasurementRecords"
    case generalMeasurementRecords = "GeneralMeasurementRecords"
    case journalRecords = "JournalRecords"
    case milestones = "Milestones"
    case medicalEvents = "MedicalEvents"
    case symptomDefinitions = "SymptomDefinitions"
    case symptomRecords = "SymptomRecords"
    case attachments = "Attachments"
    case estimationPreferences = "EstimationPreferences"
    case personalPkModels = "PersonalPkModels"
  }
}
