import Foundation
import HRTDBDomain

public struct CalibrationOptions: Sendable {
  public var maximumAmplitudeFold = 20.0, maximumAbsorptionFold = 4.0, logResidualScale = 0.30,
    sampleClusterHours = 6.0
  public var minimumDrugContribution: Double?
  public var minimumAbsorptionClusters = 3
  public var history: CalibrationHistory = .retrospective
  public var routes: RouteStrategy = .shared
  public var fallback: FitFallback = .amplitude
  public var parameters: FitParameters = .amplitude
  public var maximumClearanceFold: Double = 4
  public var minimumClusters: Int = 3
  public var isolationFraction: Double = 0.95
  public var priorLogSd: Double = 0.5
  public var credibleMass: Double = 0.95
  public var mipd = MipdOptions()
  public var hybridMipd = HybridMipdOptions()
  public var ekf = EkfOptions()
  public var ouKalman = OuKalmanOptions()
  public var fullBayes = FullBayesOptions()
  public var mcmc = McmcOptions()
  public init() {}
  var valid: Bool {
    (1.01...100).contains(maximumAmplitudeFold) && (1.01...20).contains(maximumAbsorptionFold)
      && (0.01...2).contains(logResidualScale) && (minimumDrugContribution ?? 1) > 0
      && (minimumDrugContribution ?? 1).isFinite && sampleClusterHours > 0
      && sampleClusterHours * 36_000_000_000 >= 1
      && sampleClusterHours * 36_000_000_000 < Double(Int64.max)
      && (3...Int(Int32.max)).contains(minimumAbsorptionClusters)
      && (1.01...20).contains(maximumClearanceFold) && (2...100).contains(minimumClusters)
      && (0.51...1).contains(isolationFraction) && (0.001...5).contains(priorLogSd)
      && (0.5...0.999).contains(credibleMass) && mipd.valid && hybridMipd.valid && ekf.valid
      && ouKalman.valid && fullBayes.valid && mcmc.valid
  }
}
public struct RouteAdjustment: Sendable {
  public let compoundCode: String, route: RouteOfAdministration, source: String
  public var absorptionRateMultiplier = 1.0, hydrolysisRateMultiplier = 1.0,
    eliminationRateMultiplier = 1.0, exposureMultiplier = 1.0, gelPenetrationMultiplier = 1.0,
    gelSurfaceLossMultiplier = 1.0
  public var medicationId: UUID?
  public var fastFraction: Double?
  public init(compoundCode: String, route: RouteOfAdministration, source: String) {
    self.compoundCode = PkRouteAdjustment.normalizeCode(compoundCode)
    self.route = route
    self.source = source
  }
  func apply(_ p: inout RouteParameters, layered: Bool) throws {
    let gel = layered && p.route == .transdermalGel && p.target == .estradiol
    guard !source.trimmed.isEmpty,
      [
        absorptionRateMultiplier, hydrolysisRateMultiplier, eliminationRateMultiplier,
        exposureMultiplier, gelPenetrationMultiplier, gelSurfaceLossMultiplier,
      ].allSatisfy({ (0.01...100).contains($0) }),
      fastFraction.map({
        (0...1).contains($0) && p.slowRate > 0 && (p.route.depot || p.route == .sublingual)
      }) ?? true,
      absorptionRateMultiplier == 1 || gel || p.fastRate > 0 || p.slowRate > 0
        || p.patchReleaseMcgPerDay != nil,
      hydrolysisRateMultiplier == 1 || p.hydrolysisRate > 0 || (p.slowTransitRate ?? 0) > 0,
      gel || (gelPenetrationMultiplier == 1 && gelSurfaceLossMultiplier == 1)
    else { throw HRTError.invalidRequest }
    p.fastRate *= absorptionRateMultiplier
    p.slowRate *= absorptionRateMultiplier
    p.fastFraction = fastFraction ?? p.fastFraction
    p.hydrolysisRate *= hydrolysisRateMultiplier
    p.slowTransitRate = p.slowTransitRate.map { $0 * hydrolysisRateMultiplier }
    p.eliminationRate *= eliminationRateMultiplier
    p.fastEliminationRate = p.fastEliminationRate.map { $0 * eliminationRateMultiplier }
  }
}
public struct EstimationRequest: Sendable {
  public var profileId: UUID, target: EstimationTarget, asOf: Instant, bodyWeightKg: Double,
    model: EstimationModel, calibration: CalibrationMethod
  public var labMarkerId: UUID?, baseline: Double?, parameterSetId: String
  public var shbgNmolPerL: Double?, albuminGPerDl: Double?
  public var weightHistory: [BodyMeasurementRecord] = []
  public var routeAdjustments: [RouteAdjustment] = []
  public var cpaInteraction = CpaInteractionOptions()
  public var calibrationOptions = CalibrationOptions()
  /// Limit delivery to `asOf` for patches with no known removal or planned duration.
  public var limitOpenPatchWearToCutoff = false
  public init(
    profileId: UUID, target: EstimationTarget, asOf: Instant, bodyWeightKg: Double,
    model: EstimationModel,
    calibration: CalibrationMethod = .none, labMarkerId: UUID? = nil, baseline: Double? = nil,
    parameterSetId: String = "HRTDB"
  ) {
    self.profileId = profileId
    self.target = target
    self.asOf = asOf
    self.bodyWeightKg = bodyWeightKg
    self.model = model
    self.calibration = calibration
    self.labMarkerId = labMarkerId
    self.baseline = baseline
    self.parameterSetId = parameterSetId
  }
}
