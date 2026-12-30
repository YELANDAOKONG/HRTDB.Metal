public struct VehicleType: Codable, Sendable, Hashable {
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
  public static let oil = Self(known: "Oil")
  public static let aqueous = Self(known: "Aqueous")
  public static let hydroalcoholic = Self(known: "Hydroalcoholic")
  public static let builtIns: Set<Self> = [.oil, .aqueous, .hydroalcoholic]
}
