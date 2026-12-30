import Foundation

public struct SublingualDetails: Codable, Sendable, Equatable {
  public static let quick = Self(durationMinutes: 2)
  public static let casual = Self(durationMinutes: 5)
  public static let standard = Self(durationMinutes: 10)
  public static let strict = Self(durationMinutes: 15)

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
