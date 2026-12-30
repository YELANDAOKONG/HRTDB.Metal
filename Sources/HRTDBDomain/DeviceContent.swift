import Foundation

public struct DeviceContent: Codable, Sendable, Equatable {
  public var name: String
  public var code: String?
  public var loadedMassMg: Decimal?

  public init(
    name: String,
    code: String? = nil,
    loadedMassMg: Decimal? = nil
  ) {
    self.name = name
    self.code = code
    self.loadedMassMg = loadedMassMg
  }

  enum CodingKeys: String, CodingKey {
    case name = "Name"
    case code = "Code"
    case loadedMassMg = "LoadedMassMg"
  }
}
