public struct PreparationForm: Codable, Sendable, Hashable {
  public let value: String
  public init(_ value: String) throws {
    guard !value.isEmpty, value == value.trimmed else { throw HRTError.invalidDocument }
    self.value = value
  }
  public init(from decoder: any Decoder) throws {
    let fields = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(fields.decode(String.self, forKey: .value))
  }
  enum CodingKeys: String, CodingKey { case value = "Value" }
  private init(known: String) { value = known }
  public static let solution = Self(known: "Solution")
  public static let suspension = Self(known: "Suspension")
  public static let emulsion = Self(known: "Emulsion")
  public static let gel = Self(known: "Gel")
  public static let cream = Self(known: "Cream")
  public static let tablet = Self(known: "Tablet")
  public static let capsule = Self(known: "Capsule")
  public static let patch = Self(known: "Patch")
  public static let implant = Self(known: "Implant")
  public static let powderForSuspension = Self(known: "PowderForSuspension")
  public static let builtIns: Set<Self> = [
    .solution, .suspension, .emulsion, .gel, .cream, .tablet, .capsule, .patch, .implant,
    .powderForSuspension,
  ]
}
