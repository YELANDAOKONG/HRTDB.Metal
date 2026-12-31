import Foundation
import HRTDBDomain

public struct ParameterEstimate: Sendable {
  public let route: RouteOfAdministration?, parameter: String, multiplier: Double
  public let lower: Double?, upper: Double?
}

public struct CalibrationSummary: Sendable {
  public internal(set) var estimates: [ParameterEstimate] = []
  public internal(set) var fallbackReason: String?
  public internal(set) var effectiveSamples: Double?, acceptanceRate: Double?, maximumRHat: Double?,
    driftPerYear: Double?
  public internal(set) var converged: Bool?
}

extension EstimationRequest {
  var profileSolver: Bool {
    [.none, .profile, .amplitude, .amplitudeAndAbsorption].contains(calibration)
  }
  var fitAbsorption: Bool {
    calibration == .amplitudeAndAbsorption
      || (calibration == .profile && calibrationOptions.parameters == .amplitudeAbsorption)
  }
  func validateCalibration() throws {
    let o = calibrationOptions
    guard cpaInteraction.valid, target == .estradiol || cpaInteraction == CpaInteractionOptions(),
      !cpaInteraction.applyEstradiolAmplitudeToCpa || o.routes == .shared,
      !profileSolver
        || (o.routes == .shared
          && (o.parameters == .amplitude
            || (calibration == .profile && o.parameters == .amplitudeAbsorption))),
      calibration != .ouKalman || o.parameters == .amplitude,
      calibration != .hybridMipd
        || ![.absorption, .clearance, .clearanceAbsorption].contains(o.parameters)
    else { throw HRTError.invalidRequest }
  }
}

extension AppliedDoseParameters {
  func scaled(_ absorption: Double, _ clearance: Double) -> Self {
    var dose = self
    if parameters.route.depot {
      dose.parameters.fastRate *= absorption
      dose.parameters.slowRate *= absorption
    }
    dose.parameters.eliminationRate *= clearance
    dose.parameters.fastEliminationRate = parameters.fastEliminationRate.map { $0 * clearance }
    return dose
  }
}

struct FitSnapshot: Sendable {
  var from: Int64 = 0
  var routes: [RouteOfAdministration?] = [nil]
  var state = [0.0, 0, 0, 0]
  var center: [Double]?
  var anchor: Instant?
  var status = CalibrationStatus.notRequested
  var evidence = AbsorptionDiagnostic.notRequested
  var clusters = 0
  var bound = false
  var summary = CalibrationSummary()
  var limits: [Double] = []
  func amplitude(_ request: EstimationRequest, _ time: Instant, _ i: Int) -> Double {
    guard let anchor else { return exp(state[i]) }
    let days = time.hours(since: anchor) / 24
    var a = state[i]
    let o = request.calibrationOptions
    if days > 0 {
      if request.calibration == .ouKalman { a *= exp(-days / o.ouKalman.memoryDays) }
      if let center { a = center[i] + (a - center[i]) * exp(-days / o.hybridMipd.memoryDays) }
    }
    return exp(min(limits[i], max(-limits[i], a + state.last! * days / 365.25)))
  }
  func applied(_ doses: [AppliedDoseParameters]) -> [AppliedDoseParameters] {
    doses.map { dose in
      let i = 3 * (routes.firstIndex(of: dose.parameters.route) ?? 0)
      return dose.scaled(exp(state[i + 1]), exp(state[i + 2]))
    }
  }
  func predict(_ curve: EstimationResult, _ time: Instant, isolated: RouteOfAdministration? = nil)
    -> Double
  {
    var total = 0.0
    for (n, route) in routes.enumerated() {
      let i = n * 3
      if isolated != nil && isolated != route {
        total += curve.contribution(time, route)
      } else {
        total +=
          amplitude(curve.request, time, i)
          * curve.contribution(time, route, exp(state[i + 1]), exp(state[i + 2]))
      }
    }
    return total
  }
}

extension EstimationResult {
  var doseRoutes: [RouteOfAdministration] {
    RouteOfAdministration.allCases.filter { route in
      appliedParameters.contains { $0.parameters.route == route }
    }
  }
  func contribution(
    _ time: Instant, _ route: RouteOfAdministration?, _ absorption: Double = 1,
    _ clearance: Double = 1
  ) -> Double {
    let kg = volumeWeight(at: time)
    let doses = population.isEmpty ? appliedParameters : population
    var total = 0.0
    for dose in doses where route == nil || dose.parameters.route == route {
      let adjusted = clearance == 1 ? dose : dose.scaled(1, clearance)
      total += adjusted.concentration(time, absorption, kg)
    }
    return total
  }
  func snapshot(at time: Instant) -> FitSnapshot {
    timeline.last { $0.from <= time.ticks } ?? FitSnapshot()
  }
  public var calibration: CalibrationSummary { timeline.last?.summary ?? CalibrationSummary() }
  public func calibration(at time: Instant) -> CalibrationSummary { snapshot(at: time).summary }
  public func appliedParameters(at time: Instant) -> [AppliedDoseParameters] {
    population.isEmpty ? appliedParameters : snapshot(at: time).applied(population)
  }
  public func withCpa(
    _ cpa: EstimationResult, at time: Instant, options: CpaInteractionOptions? = nil
  ) throws -> (estradiol: ConcentrationEstimate, cpa: ConcentrationEstimate) {
    let o = options ?? request.cpaInteraction
    guard o.valid, request.target == .estradiol, cpa.request.target == .cyproteroneAcetate,
      request.profileId == cpa.request.profileId, request.asOf == cpa.request.asOf,
      !o.applyEstradiolAmplitudeToCpa || request.calibrationOptions.routes == .shared
    else { throw HRTError.invalidRequest }
    let e = at(time)
    let c = cpa.at(time)
    let scale = o.applyEstradiolAmplitudeToCpa ? snapshot(at: time).amplitude(request, time, 0) : 1
    var x = e.exogenous
    if o.applyCpaInhibitionToEstradiol {
      guard let level = c.total else { throw HRTError.invalidRequest }
      if level > 0 {
        x /= 1 - o.maximumInhibition / (1 + pow(o.halfMaxNgPerMl / (level * scale), o.hillExponent))
      }
    }
    return (
      .init(
        at: time, exogenous: x,
        total: e.hasIncompleteHistory ? nil : request.baseline.map { $0 + x },
        hasIncompleteHistory: e.hasIncompleteHistory, usesPlannedWear: e.usesPlannedWear),
      .init(
        at: time, exogenous: c.exogenous * scale, total: c.total.map { $0 * scale },
        hasIncompleteHistory: c.hasIncompleteHistory, usesPlannedWear: c.usesPlannedWear)
    )
  }
}
