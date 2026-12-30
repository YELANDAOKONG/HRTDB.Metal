import Foundation

public struct PatchDetails: Codable, Sendable, Equatable {
  public var releaseMcgPerDay: Decimal?
  public var plannedWearHours: Decimal?

  public init(
    releaseMcgPerDay: Decimal? = nil,
    plannedWearHours: Decimal? = nil
  ) {
    self.releaseMcgPerDay = releaseMcgPerDay
    self.plannedWearHours = plannedWearHours
  }

  enum CodingKeys: String, CodingKey {
    case releaseMcgPerDay = "ReleaseMcgPerDay"
    case plannedWearHours = "PlannedWearHours"
  }
}
