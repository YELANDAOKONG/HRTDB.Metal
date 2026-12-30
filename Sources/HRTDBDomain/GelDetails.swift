import Foundation

public struct GelDetails: Codable, Sendable, Equatable {
  public var areaCm2: Decimal?
  public var washAfterHours: Decimal?
  public var coApplied: TopicalProduct?
  public var productName: String?

  public init(
    areaCm2: Decimal? = nil,
    washAfterHours: Decimal? = nil,
    coApplied: TopicalProduct? = nil,
    productName: String? = nil
  ) {
    self.areaCm2 = areaCm2
    self.washAfterHours = washAfterHours
    self.coApplied = coApplied
    self.productName = productName
  }

  enum CodingKeys: String, CodingKey {
    case areaCm2 = "AreaCm2"
    case washAfterHours = "WashAfterHours"
    case coApplied = "CoApplied"
    case productName = "ProductName"
  }
}
