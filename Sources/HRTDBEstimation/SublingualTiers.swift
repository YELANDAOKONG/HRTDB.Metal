import Foundation
import HRTDBDomain

public struct SublingualTiers: Codable, Sendable, Equatable {
  public var quick: Double
  public var casual: Double
  public var standard: Double
  public var strict: Double

  public init(
    quick: Double,
    casual: Double,
    standard: Double,
    strict: Double
  ) {
    self.quick = quick
    self.casual = casual
    self.standard = standard
    self.strict = strict
  }

  enum CodingKeys: String, CodingKey {
    case quick = "Quick"
    case casual = "Casual"
    case standard = "Standard"
    case strict = "Strict"
  }
}
