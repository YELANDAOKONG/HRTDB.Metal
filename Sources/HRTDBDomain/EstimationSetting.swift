import Foundation

public struct EstimationSetting: Codable, Equatable, Sendable {
  public var name: String
  public var decimalValue: Decimal?
  public var booleanValue: Bool?
  public var textValue: String?
  public var unit: String?

  public init(
    name: String,
    decimalValue: Decimal? = nil,
    booleanValue: Bool? = nil,
    textValue: String? = nil,
    unit: String? = nil
  ) {
    self.name = name
    self.decimalValue = decimalValue
    self.booleanValue = booleanValue
    self.textValue = textValue
    self.unit = unit
  }

  enum CodingKeys: String, CodingKey {
    case name = "Name"
    case decimalValue = "DecimalValue"
    case booleanValue = "BooleanValue"
    case textValue = "TextValue"
    case unit = "Unit"
  }

  public var isValid: Bool {
    !name.trimmed.isEmpty && name == name.trimmed && unit?.trimmed.isEmpty != true
      && [decimalValue != nil, booleanValue != nil, textValue != nil].filter { $0 }.count == 1
      && decimalValue?.isNaN != true
  }

  public static func valid(_ settings: [Self]) -> Bool {
    settings.allSatisfy(\.isValid) && Set(settings.map(\.name)).count == settings.count
  }
}
