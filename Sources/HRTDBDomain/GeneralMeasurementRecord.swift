import Foundation

public struct GeneralMeasurementRecord: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var date: LocalDate
  public var time: LocalTime?
  public var type: GeneralMeasurementType
  public var value: Decimal
  public var unit: GeneralMeasurementUnit
  public var notes: String?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    date: LocalDate,
    time: LocalTime? = nil,
    type: GeneralMeasurementType,
    value: Decimal,
    unit: GeneralMeasurementUnit,
    notes: String? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.date = date
    self.time = time
    self.type = type
    self.value = value
    self.unit = unit
    self.notes = notes
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case date = "Date"
    case time = "Time"
    case type = "Type"
    case value = "Value"
    case unit = "Unit"
    case notes = "Notes"
  }
}
