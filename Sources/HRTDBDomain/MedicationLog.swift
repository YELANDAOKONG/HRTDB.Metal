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
  public var administrationSite: String?
  public var gelAreaCm2: Decimal?
  public var gelWashAfterHours: Decimal?
  public var sublingualDurationMinutes: Decimal?
  public var patchReleaseMcgPerDay: Decimal?
  public var plannedWearHours: Decimal?
  public var status: MedicationStatus
  public var planDoseId: UUID?
  public var scheduledAt: Instant?
  public var deferredUntil: Instant?
  public var scheduledDose: Decimal?
  public var scheduledDoseUnit: MedicationDoseUnit?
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
    administrationSite: String? = nil,
    gelAreaCm2: Decimal? = nil,
    gelWashAfterHours: Decimal? = nil,
    sublingualDurationMinutes: Decimal? = nil,
    patchReleaseMcgPerDay: Decimal? = nil,
    plannedWearHours: Decimal? = nil,
    status: MedicationStatus = .completed,
    planDoseId: UUID? = nil,
    scheduledAt: Instant? = nil,
    deferredUntil: Instant? = nil,
    scheduledDose: Decimal? = nil,
    scheduledDoseUnit: MedicationDoseUnit? = nil,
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
    self.administrationSite = administrationSite
    self.gelAreaCm2 = gelAreaCm2
    self.gelWashAfterHours = gelWashAfterHours
    self.sublingualDurationMinutes = sublingualDurationMinutes
    self.patchReleaseMcgPerDay = patchReleaseMcgPerDay
    self.plannedWearHours = plannedWearHours
    self.status = status
    self.planDoseId = planDoseId
    self.scheduledAt = scheduledAt
    self.deferredUntil = deferredUntil
    self.scheduledDose = scheduledDose
    self.scheduledDoseUnit = scheduledDoseUnit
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
    case administrationSite = "AdministrationSite"
    case gelAreaCm2 = "GelAreaCm2"
    case gelWashAfterHours = "GelWashAfterHours"
    case sublingualDurationMinutes = "SublingualDurationMinutes"
    case patchReleaseMcgPerDay = "PatchReleaseMcgPerDay"
    case plannedWearHours = "PlannedWearHours"
    case status = "Status"
    case planDoseId = "PlanDoseId"
    case scheduledAt = "ScheduledAt"
    case deferredUntil = "DeferredUntil"
    case scheduledDose = "ScheduledDose"
    case scheduledDoseUnit = "ScheduledDoseUnit"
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
