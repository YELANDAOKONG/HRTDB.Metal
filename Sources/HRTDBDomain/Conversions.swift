import Foundation

extension LengthUnit {
  public func convert(_ v: Decimal, to: Self) -> Decimal {
    self == to ? v : self == .inch ? v * 2.54 : v / 2.54
  }
}
extension MassUnit {
  public func convert(_ v: Decimal, to: Self) -> Decimal {
    let factor: Decimal = 2.20462262184878
    return self == to ? v : self == .kilogram ? v * factor : v / factor
  }
}
extension GeneralMeasurementUnit {
  public func convert(_ v: Decimal, to: Self) throws -> Decimal {
    if self == to { return v }
    switch (self, to) {
    case (.mmhg, .kPa): return v * 101.325 / 760
    case (.kPa, .mmhg): return v * 760 / 101.325
    case (.celsius, .fahrenheit): return v * 9 / 5 + 32
    case (.fahrenheit, .celsius): return (v - 32) * 5 / 9
    case (.mmolPerL, .mgPerDl): return v * 18.0156
    case (.mgPerDl, .mmolPerL): return v / 18.0156
    default: throw HRTError.incompatibleUnits
    }
  }
}
extension LabUnit {
  private enum Dimension { case mass, moles, activity }
  private var scale: (Dimension, Int)? {
    switch self {
    case .gPerDl: (.mass, 1)
    case .gPerL: (.mass, 0)
    case .mgPerDl: (.mass, -2)
    case .ugPerMl: (.mass, -3)
    case .ugPerDl: (.mass, -5)
    case .ugPerL, .ngPerMl: (.mass, -6)
    case .ngPerDl: (.mass, -8)
    case .ngPerL, .pgPerMl: (.mass, -9)
    case .pgPerDl: (.mass, -11)
    case .pgPerL: (.mass, -12)
    case .nmolPerMl: (.moles, -6)
    case .nmolPerDl: (.moles, -8)
    case .nmolPerL: (.moles, -9)
    case .pmolPerDl: (.moles, -11)
    case .pmolPerL: (.moles, -12)
    case .mmolPerL: (.moles, -3)
    case .iuPerMl: (.activity, 3)
    case .miuPerMl, .iuPerL: (.activity, 0)
    case .microIuPerMl, .miuPerL: (.activity, -3)
    default: nil
    }
  }
  public func convert(
    _ v: Decimal, to: Self, molecularWeight: Decimal? = nil, iuPerGram: Decimal? = nil
  ) throws -> Decimal {
    if self == to { return v }
    guard let (a, x) = scale, let (b, y) = to.scale else { throw HRTError.incompatibleUnits }
    let n = v * Decimal(sign: .plus, exponent: x - y, significand: 1)
    if a == b { return n }
    func grams(_ unit: Dimension) throws -> Decimal {
      switch unit {
      case .mass: return 1
      case .moles: if let molecularWeight, molecularWeight > 0 { return molecularWeight }
      case .activity: if let iuPerGram, iuPerGram > 0 { return 1 / iuPerGram }
      }
      throw HRTError.incompatibleUnits
    }
    return try n * grams(a) / grams(b)
  }
}
extension HormoneMass {
  public static func find(_ code: String?) -> Self? {
    let weights: [String: Decimal] = [
      "E1": 270.37, "E2": 272.38, "E3": 288.38, "P4": 314.46, "T": 288.42, "EB": 376.5, "EV": 356.5,
      "EC": 396.58, "EN": 384.56, "EEN": 384.56, "EU": 440.7, "TC": 412.61, "TE": 400.59,
      "TU": 456.7,
    ]
    guard let key = code?.normalized, let w = weights[key] else { return nil }
    let parent =
      ["EB", "EV", "EC", "EN", "EEN", "EU"].contains(key) ? "E2" : key.hasPrefix("T") ? "T" : key
    return .init(parentCode: parent, molecularWeight: w, parentMolecularWeight: weights[parent]!)
  }
  public func parentMassMg(_ mg: Decimal) throws -> Decimal {
    guard mg >= 0, molecularWeight > 0, parentMolecularWeight > 0 else {
      throw HRTError.invalidDose
    }
    var value = mg * parentMolecularWeight / molecularWeight
    var result = Decimal()
    // System.Decimal retains at most 28 fractional places and a 96-bit coefficient.
    var places = 28
    while places > 0
      && abs(value)
        > Decimal(
          sign: .plus, exponent: -places,
          significand: Decimal(string: "79228162514264337593543950335")!)
    { places -= 1 }
    NSDecimalRound(&result, &value, places, .bankers)
    return result
  }
}
