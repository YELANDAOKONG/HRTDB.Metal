import Foundation

public struct DoseEstimationInput: Codable, Sendable, Equatable {
  public var algorithmId: String
  public var name: String
  public var value: Decimal
  public var unit: String?

  public init(
    algorithmId: String,
    name: String,
    value: Decimal,
    unit: String? = nil
  ) {
    self.algorithmId = algorithmId
    self.name = name
    self.value = value
    self.unit = unit
  }

  enum CodingKeys: String, CodingKey {
    case algorithmId = "AlgorithmId"
    case name = "Name"
    case value = "Value"
    case unit = "Unit"
  }
}
