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

  func fraction(at minutes: Decimal) -> Double {
    let first = SublingualDetails.quick.durationMinutes
    let second = SublingualDetails.casual.durationMinutes
    let third = SublingualDetails.standard.durationMinutes
    let last = SublingualDetails.strict.durationMinutes
    func interpolate(_ start: Decimal, _ end: Decimal, _ lower: Double, _ upper: Double) -> Double {
      let progress = ((minutes - start) / (end - start)).scalar
      return lower + progress * (upper - lower)
    }
    if minutes <= first { return quick }
    if minutes < second { return interpolate(first, second, quick, casual) }
    if minutes < third { return interpolate(second, third, casual, standard) }
    if minutes < last { return interpolate(third, last, standard, strict) }
    return strict
  }

  enum CodingKeys: String, CodingKey {
    case quick = "Quick"
    case casual = "Casual"
    case standard = "Standard"
    case strict = "Strict"
  }
}
