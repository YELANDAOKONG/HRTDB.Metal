public struct BodyRegion: Codable, Sendable, Hashable {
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
  public static let arm = Self(known: "Arm")
  public static let upperArm = Self(known: "UpperArm")
  public static let forearm = Self(known: "Forearm")
  public static let shoulder = Self(known: "Shoulder")
  public static let abdomen = Self(known: "Abdomen")
  public static let thigh = Self(known: "Thigh")
  public static let buttock = Self(known: "Buttock")
  public static let hip = Self(known: "Hip")
  public static let chest = Self(known: "Chest")
  public static let back = Self(known: "Back")
  public static let scrotum = Self(known: "Scrotum")
  public static let builtIns: Set<Self> = [
    .arm, .upperArm, .forearm, .shoulder, .abdomen, .thigh, .buttock, .hip, .chest, .back, .scrotum,
  ]
}
