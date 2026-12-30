import Foundation

public struct PkParameterValue: Codable, Sendable, Equatable {
  public var row: Int32
  public var column: Int32
  public var value: Decimal
  public var at: Instant?

  public init(
    row: Int32 = 0,
    column: Int32 = 0,
    value: Decimal,
    at: Instant? = nil
  ) {
    self.row = row
    self.column = column
    self.value = value
    self.at = at
  }

  enum CodingKeys: String, CodingKey {
    case row = "Row"
    case column = "Column"
    case value = "Value"
    case at = "At"
  }
}
