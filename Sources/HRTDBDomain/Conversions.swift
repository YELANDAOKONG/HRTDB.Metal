import Foundation

extension LengthUnit {
  public func convert(_ v: Decimal, to: Self) -> Decimal {
    self == to
      ? v
      : self == .inch
        ? v * Decimal(sign: .plus, exponent: -2, significand: 254)
        : v / Decimal(sign: .plus, exponent: -2, significand: 254)
  }
}
extension MassUnit {
  public func convert(_ v: Decimal, to: Self) -> Decimal {
    let factor: Decimal = Decimal(
      sign: .plus, exponent: -14, significand: Decimal(Int64(220_462_262_184_878)))
    return self == to ? v : self == .kilogram ? v * factor : v / factor
  }
}
extension GeneralMeasurementUnit {
  public func canConvert(to target: Self) -> Bool { (try? convert(1, to: target)) != nil }
  public func convert(_ v: Decimal, to: Self) throws -> Decimal {
    if self == to { return v }
    switch (self, to) {
    case (.mmhg, .kPa): return v * Decimal(sign: .plus, exponent: -3, significand: 101325) / 760
    case (.kPa, .mmhg): return v * 760 / Decimal(sign: .plus, exponent: -3, significand: 101325)
    case (.celsius, .fahrenheit): return v * 9 / 5 + 32
    case (.fahrenheit, .celsius): return (v - 32) * 5 / 9
    case (.mmolPerL, .mgPerDl): return v * Decimal(sign: .plus, exponent: -4, significand: 180156)
    case (.mgPerDl, .mmolPerL): return v / Decimal(sign: .plus, exponent: -4, significand: 180156)
    default: throw HRTError.incompatibleUnits
    }
  }
}
// Decimal literals pass through Double. Specify the label digits and scale explicitly.
public enum MolecularWeights {
  public static let estradiol: Decimal = Decimal(sign: .plus, exponent: -2, significand: 27238),
    estrone: Decimal = Decimal(sign: .plus, exponent: -2, significand: 27037),
    estriol: Decimal = Decimal(sign: .plus, exponent: -2, significand: 28838),
    testosterone: Decimal = Decimal(sign: .plus, exponent: -2, significand: 28842)
  public static let dht: Decimal = Decimal(sign: .plus, exponent: -2, significand: 29044),
    dhea: Decimal = Decimal(sign: .plus, exponent: -2, significand: 28842),
    dheaS: Decimal = Decimal(sign: .plus, exponent: -2, significand: 36850),
    progesterone: Decimal = Decimal(sign: .plus, exponent: -2, significand: 31446),
    cortisol: Decimal = Decimal(sign: .plus, exponent: -2, significand: 36246),
    aldosterone: Decimal = Decimal(sign: .plus, exponent: -2, significand: 36044)
}
public enum ClinicalIUFactors { public static let prolactin: Decimal = 21200 }
extension LabUnit {
  public func canConvertDirectly(to target: Self) -> Bool {
    self == target || (scale != nil && scale?.0 == target.scale?.0)
  }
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
    guard (molecularWeight ?? 1) > 0, (iuPerGram ?? 1) > 0, let (a, x) = scale,
      let (b, y) = to.scale
    else { throw HRTError.incompatibleUnits }
    let n = v * Decimal(sign: .plus, exponent: x - y, significand: 1)
    if a == b { return n }
    switch (a, b) {
    case (.mass, .moles): if let molecularWeight { return n / molecularWeight }
    case (.moles, .mass): if let molecularWeight { return n * molecularWeight }
    case (.mass, .activity): if let iuPerGram { return n * iuPerGram }
    case (.activity, .mass): if let iuPerGram { return n / iuPerGram }
    default: break
    }
    throw HRTError.incompatibleUnits
  }
}
extension HormoneMass {
  public static func find(_ code: String?) -> Self? {
    let weights: [String: Decimal] = [
      "E1": MolecularWeights.estrone, "E2": MolecularWeights.estradiol,
      "E3": MolecularWeights.estriol, "P4": MolecularWeights.progesterone,
      "T": MolecularWeights.testosterone,
      "EB": Decimal(sign: .plus, exponent: -1, significand: 3765),
      "EV": Decimal(sign: .plus, exponent: -1, significand: 3565),
      "EC": Decimal(sign: .plus, exponent: -2, significand: 39658),
      "EN": Decimal(sign: .plus, exponent: -2, significand: 38456),
      "EEN": Decimal(sign: .plus, exponent: -2, significand: 38456),
      "EU": Decimal(sign: .plus, exponent: -1, significand: 4407),
      "TC": Decimal(sign: .plus, exponent: -2, significand: 41261),
      "TE": Decimal(sign: .plus, exponent: -2, significand: 40059),
      "TU": Decimal(sign: .plus, exponent: -1, significand: 4567),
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
