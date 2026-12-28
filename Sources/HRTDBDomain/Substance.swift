import Foundation

public struct Substance: Codable, Sendable, Equatable {
  public var code: String
  public var name: String
  public var category: MedicationCategory
  public var commonRoutes: [RouteOfAdministration]

  public init(
    code: String,
    name: String,
    category: MedicationCategory,
    commonRoutes: [RouteOfAdministration] = []
  ) {
    self.code = code
    self.name = name
    self.category = category
    self.commonRoutes = commonRoutes
  }

  enum CodingKeys: String, CodingKey {
    case code = "Code"
    case name = "Name"
    case category = "Category"
    case commonRoutes = "CommonRoutes"
  }
}
