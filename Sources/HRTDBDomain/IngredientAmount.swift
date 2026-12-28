import Foundation

public struct IngredientAmount: Codable, Sendable, Equatable {
  public var name: String
  public var code: String?
  public var massMg: Decimal

  public init(
    name: String,
    code: String? = nil,
    massMg: Decimal
  ) {
    self.name = name
    self.code = code
    self.massMg = massMg
  }

  enum CodingKeys: String, CodingKey {
    case name = "Name"
    case code = "Code"
    case massMg = "MassMg"
  }
}
