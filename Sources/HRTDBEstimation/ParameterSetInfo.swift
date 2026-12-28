import Foundation
import HRTDBDomain

public struct ParameterSetInfo: Codable, Sendable, Equatable {
  public var id: String
  public var name: String
  public var source: String
  public var applicability: String

  public init(
    id: String,
    name: String,
    source: String,
    applicability: String
  ) {
    self.id = id
    self.name = name
    self.source = source
    self.applicability = applicability
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case name = "Name"
    case source = "Source"
    case applicability = "Applicability"
  }
}
