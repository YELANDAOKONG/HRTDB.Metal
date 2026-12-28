import Foundation

public struct IngredientDose: Codable, Sendable, Equatable {
  public var name: String
  public var code: String?
  public var compoundMassMg: Decimal?
  public var conversion: HormoneMass?
  public var activeEquivalentMg: Decimal?

  public init(
    name: String,
    code: String? = nil,
    compoundMassMg: Decimal? = nil,
    conversion: HormoneMass? = nil,
    activeEquivalentMg: Decimal? = nil
  ) {
    self.name = name
    self.code = code
    self.compoundMassMg = compoundMassMg
    self.conversion = conversion
    self.activeEquivalentMg = activeEquivalentMg
  }

  enum CodingKeys: String, CodingKey {
    case name = "Name"
    case code = "Code"
    case compoundMassMg = "CompoundMassMg"
    case conversion = "Conversion"
    case activeEquivalentMg = "ActiveEquivalentMg"
  }
}
