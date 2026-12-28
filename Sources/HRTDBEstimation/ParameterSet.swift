import Foundation
import HRTDBDomain

public struct ParameterSet: Codable, Sendable, Equatable {
  public var info: ParameterSetInfo
  public var entries: [RouteParameters]
  public var sublingual: SublingualTiers?
  public var layeredGelRoute: RouteParameters?
  public var layeredGels: [LayeredGelParameters]?

  public init(
    info: ParameterSetInfo,
    entries: [RouteParameters] = [],
    sublingual: SublingualTiers? = nil,
    layeredGelRoute: RouteParameters? = nil,
    layeredGels: [LayeredGelParameters]? = []
  ) {
    self.info = info
    self.entries = entries
    self.sublingual = sublingual
    self.layeredGelRoute = layeredGelRoute
    self.layeredGels = layeredGels
  }

  enum CodingKeys: String, CodingKey {
    case info = "Info"
    case entries = "Entries"
    case sublingual = "Sublingual"
    case layeredGelRoute = "LayeredGelRoute"
    case layeredGels = "LayeredGels"
  }
}
