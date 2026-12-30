import Foundation

public struct MedicationLog: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var medicationId: UUID?
  public var inventoryLotId: UUID?
  public var date: LocalDate
  public var time: LocalTime?
  public var isTimestampEstimated: Bool
  public var eventType: MedicationEventType
  public var startEventId: UUID?
  public var administration: AdministrationDetails
  public var bodyWeightKg: Decimal?
  public var estimationInputs: [DoseEstimationInput]
  public var status: MedicationStatus
  public var planDoseId: UUID?
  public var scheduledAt: Instant?
  public var deferredUntil: Instant?
  public var plannedDose: DoseDefinition?
  public var snapshot: DoseSnapshot?
  public var sourceApp: String?
  public var externalId: String?
  public var dose: Decimal?
  public var doseUnit: MedicationDoseUnit?
  public var isDoseEstimated: Bool
  public var isDoseUnknown: Bool
  public var route: RouteOfAdministration
  public var notes: String?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    medicationId: UUID? = nil,
    inventoryLotId: UUID? = nil,
    date: LocalDate,
    time: LocalTime? = nil,
    isTimestampEstimated: Bool = false,
    eventType: MedicationEventType = .administration,
    startEventId: UUID? = nil,
    administration: AdministrationDetails = .init(),
    bodyWeightKg: Decimal? = nil,
    estimationInputs: [DoseEstimationInput] = [],
    status: MedicationStatus = .completed,
    planDoseId: UUID? = nil,
    scheduledAt: Instant? = nil,
    deferredUntil: Instant? = nil,
    plannedDose: DoseDefinition? = nil,
    snapshot: DoseSnapshot? = nil,
    sourceApp: String? = nil,
    externalId: String? = nil,
    dose: Decimal? = nil,
    doseUnit: MedicationDoseUnit? = nil,
    isDoseEstimated: Bool = false,
    isDoseUnknown: Bool = false,
    route: RouteOfAdministration,
    notes: String? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.medicationId = medicationId
    self.inventoryLotId = inventoryLotId
    self.date = date
    self.time = time
    self.isTimestampEstimated = isTimestampEstimated
    self.eventType = eventType
    self.startEventId = startEventId
    self.administration = administration
    self.bodyWeightKg = bodyWeightKg
    self.estimationInputs = estimationInputs
    self.status = status
    self.planDoseId = planDoseId
    self.scheduledAt = scheduledAt
    self.deferredUntil = deferredUntil
    self.plannedDose = plannedDose
    self.snapshot = snapshot
    self.sourceApp = sourceApp
    self.externalId = externalId
    self.dose = dose
    self.doseUnit = doseUnit
    self.isDoseEstimated = isDoseEstimated
    self.isDoseUnknown = isDoseUnknown
    self.route = route
    self.notes = notes
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case medicationId = "MedicationId"
    case inventoryLotId = "InventoryLotId"
    case date = "Date"
    case time = "Time"
    case isTimestampEstimated = "IsTimestampEstimated"
    case eventType = "EventType"
    case startEventId = "StartEventId"
    case administration = "Administration"
    case bodyWeightKg = "BodyWeightKg"
    case estimationInputs = "EstimationInputs"
    case status = "Status"
    case planDoseId = "PlanDoseId"
    case scheduledAt = "ScheduledAt"
    case deferredUntil = "DeferredUntil"
    case plannedDose = "PlannedDose"
    case snapshot = "Snapshot"
    case sourceApp = "SourceApp"
    case externalId = "ExternalId"
    case dose = "Dose"
    case doseUnit = "DoseUnit"
    case isDoseEstimated = "IsDoseEstimated"
    case isDoseUnknown = "IsDoseUnknown"
    case route = "Route"
    case notes = "Notes"
  }
}
