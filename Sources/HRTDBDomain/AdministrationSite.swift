import Foundation

public struct AdministrationSite: Codable, Sendable, Equatable {
  public var region: BodyRegion
  public var side: Laterality?
  public var description: String?

  public init(
    region: BodyRegion,
    side: Laterality? = nil,
    description: String? = nil
  ) {
    self.region = region
    self.side = side
    self.description = description
  }

  enum CodingKeys: String, CodingKey {
    case region = "Region"
    case side = "Side"
    case description = "Description"
  }
}
