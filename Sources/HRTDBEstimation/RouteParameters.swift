import Foundation
import HRTDBDomain

public struct RouteParameters: Codable, Sendable, Equatable {
  public var compoundCode: String
  public var target: EstimationTarget
  public var route: RouteOfAdministration
  public var fastFraction: Double
  public var fastRate: Double
  public var slowRate: Double
  public var hydrolysisRate: Double
  public var eliminationRate: Double
  public var fastExposure: Double
  public var slowExposure: Double
  public var fastLagHours: Double
  /// Fixed apparent volume in liters takes precedence over weight scaling.
  public var fixedVolumeLiters: Double?
  public var litersPerKg: Double
  public var source: String
  public var brandName: String?
  public var strengthMg: Decimal?
  public var strengthUnit: MedicationDoseUnit?
  public var patchReleaseMcgPerDay: Decimal?
  /// Default time for an implant to release its full load at a constant rate.
  public var defaultImplantReleaseHours: Double?
  public var fastEliminationRate: Double?
  public var slowTransitRate: Double?
  public var swallowedRecyclingExposure: Double
  public var requiresOilVehicle: Bool

  public init(
    compoundCode: String,
    target: EstimationTarget,
    route: RouteOfAdministration,
    fastFraction: Double,
    fastRate: Double,
    slowRate: Double,
    hydrolysisRate: Double,
    eliminationRate: Double,
    fastExposure: Double,
    slowExposure: Double,
    fastLagHours: Double,
    litersPerKg: Double,
    fixedVolumeLiters: Double? = nil,
    source: String,
    brandName: String? = nil,
    strengthMg: Decimal? = nil,
    strengthUnit: MedicationDoseUnit? = nil,
    patchReleaseMcgPerDay: Decimal? = nil,
    defaultImplantReleaseHours: Double? = nil,
    fastEliminationRate: Double? = nil,
    slowTransitRate: Double? = nil,
    swallowedRecyclingExposure: Double,
    requiresOilVehicle: Bool = false
  ) {
    self.compoundCode = compoundCode
    self.target = target
    self.route = route
    self.fastFraction = fastFraction
    self.fastRate = fastRate
    self.slowRate = slowRate
    self.hydrolysisRate = hydrolysisRate
    self.eliminationRate = eliminationRate
    self.fastExposure = fastExposure
    self.slowExposure = slowExposure
    self.fastLagHours = fastLagHours
    self.litersPerKg = litersPerKg
    self.fixedVolumeLiters = fixedVolumeLiters
    self.source = source
    self.brandName = brandName
    self.strengthMg = strengthMg
    self.strengthUnit = strengthUnit
    self.patchReleaseMcgPerDay = patchReleaseMcgPerDay
    self.defaultImplantReleaseHours = defaultImplantReleaseHours
    self.fastEliminationRate = fastEliminationRate
    self.slowTransitRate = slowTransitRate
    self.swallowedRecyclingExposure = swallowedRecyclingExposure
    self.requiresOilVehicle = requiresOilVehicle
  }

  enum CodingKeys: String, CodingKey {
    case compoundCode = "CompoundCode"
    case target = "Target"
    case route = "Route"
    case fastFraction = "FastFraction"
    case fastRate = "FastRate"
    case slowRate = "SlowRate"
    case hydrolysisRate = "HydrolysisRate"
    case eliminationRate = "EliminationRate"
    case fastExposure = "FastExposure"
    case slowExposure = "SlowExposure"
    case fastLagHours = "FastLagHours"
    case fixedVolumeLiters = "FixedVolumeLiters"
    case litersPerKg = "LitersPerKg"
    case source = "Source"
    case brandName = "BrandName"
    case strengthMg = "StrengthMg"
    case strengthUnit = "StrengthUnit"
    case patchReleaseMcgPerDay = "PatchReleaseMcgPerDay"
    case defaultImplantReleaseHours = "DefaultImplantReleaseHours"
    case fastEliminationRate = "FastEliminationRate"
    case slowTransitRate = "SlowTransitRate"
    case swallowedRecyclingExposure = "SwallowedRecyclingExposure"
    case requiresOilVehicle = "RequiresOilVehicle"
  }
}
