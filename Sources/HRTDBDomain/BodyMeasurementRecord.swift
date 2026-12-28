import Foundation

public struct BodyMeasurementRecord: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var date: LocalDate
  public var time: LocalTime?
  public var height: Decimal?
  public var heightUnit: LengthUnit?
  public var weight: Decimal?
  public var weightUnit: MassUnit?
  public var bust: Decimal?
  public var underbust: Decimal?
  public var waist: Decimal?
  public var hips: Decimal?
  public var circumferenceUnit: LengthUnit?
  public var notes: String?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    date: LocalDate,
    time: LocalTime? = nil,
    height: Decimal? = nil,
    heightUnit: LengthUnit? = nil,
    weight: Decimal? = nil,
    weightUnit: MassUnit? = nil,
    bust: Decimal? = nil,
    underbust: Decimal? = nil,
    waist: Decimal? = nil,
    hips: Decimal? = nil,
    circumferenceUnit: LengthUnit? = nil,
    notes: String? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.date = date
    self.time = time
    self.height = height
    self.heightUnit = heightUnit
    self.weight = weight
    self.weightUnit = weightUnit
    self.bust = bust
    self.underbust = underbust
    self.waist = waist
    self.hips = hips
    self.circumferenceUnit = circumferenceUnit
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
    case height = "Height"
    case heightUnit = "HeightUnit"
    case weight = "Weight"
    case weightUnit = "WeightUnit"
    case bust = "Bust"
    case underbust = "Underbust"
    case waist = "Waist"
    case hips = "Hips"
    case circumferenceUnit = "CircumferenceUnit"
    case notes = "Notes"
  }
}
