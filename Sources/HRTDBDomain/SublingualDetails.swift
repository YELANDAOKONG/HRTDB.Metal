import Foundation

public struct SublingualDetails: Codable, Sendable, Equatable {
  public var durationMinutes: Decimal

  public init(
    durationMinutes: Decimal
  ) {
    self.durationMinutes = durationMinutes
  }

  enum CodingKeys: String, CodingKey {
    case durationMinutes = "DurationMinutes"
  }
}
