import Foundation

public struct ActiveIngredient: Codable, Sendable, Equatable {
  public var substanceName: String
  public var substanceCode: String?
  public var strength: Decimal
  public var perUnit: MedicationDoseUnit
  public var isPercent: Bool

  public init(
    substanceName: String,
    substanceCode: String? = nil,
    strength: Decimal,
    perUnit: MedicationDoseUnit,
    isPercent: Bool = false
  ) {
    self.substanceName = substanceName
    self.substanceCode = substanceCode
    self.strength = strength
    self.perUnit = perUnit
    self.isPercent = isPercent
  }

  enum CodingKeys: String, CodingKey {
    case substanceName = "SubstanceName"
    case substanceCode = "SubstanceCode"
    case strength = "Strength"
    case perUnit = "PerUnit"
    case isPercent = "IsPercent"
  }
}
