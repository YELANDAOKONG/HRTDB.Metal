import Foundation

public struct Profile: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var displayName: String?
  public var dateOfBirth: LocalDate?
  public var agab: BiologicalSex?
  public var hrtType: HrtType?
  public var hrtStartDate: LocalDate?
  public var height: Decimal?
  public var heightUnit: LengthUnit?
  public var weight: Decimal?
  public var weightUnit: MassUnit?
  public var notes: String?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    displayName: String? = nil,
    dateOfBirth: LocalDate? = nil,
    agab: BiologicalSex? = nil,
    hrtType: HrtType? = nil,
    hrtStartDate: LocalDate? = nil,
    height: Decimal? = nil,
    heightUnit: LengthUnit? = nil,
    weight: Decimal? = nil,
    weightUnit: MassUnit? = nil,
    notes: String? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.displayName = displayName
    self.dateOfBirth = dateOfBirth
    self.agab = agab
    self.hrtType = hrtType
    self.hrtStartDate = hrtStartDate
    self.height = height
    self.heightUnit = heightUnit
    self.weight = weight
    self.weightUnit = weightUnit
    self.notes = notes
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case displayName = "DisplayName"
    case dateOfBirth = "DateOfBirth"
    case agab = "Agab"
    case hrtType = "HrtType"
    case hrtStartDate = "HrtStartDate"
    case height = "Height"
    case heightUnit = "HeightUnit"
    case weight = "Weight"
    case weightUnit = "WeightUnit"
    case notes = "Notes"
  }
}
