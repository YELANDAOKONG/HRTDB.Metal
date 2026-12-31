import Foundation
import HRTDBDomain

struct FitProblem {
  let curve: EstimationResult
  let samples: [LabDiagnostic]
  let weights: [Double]
  let parameters: FitParameters
  let isolated: [RouteOfAdministration?]
  let active: [Int]
  let base: FitSnapshot
  var options: CalibrationOptions { curve.request.calibrationOptions }
  var method: CalibrationMethod { curve.request.calibration }

  init(
    _ curve: EstimationResult, _ samples: [LabDiagnostic], _ weights: [Double], _ clusters: Int,
    _ parameters: FitParameters
  ) {
    self.curve = curve
    self.samples = samples
    self.weights = weights
    self.parameters = parameters
    let o = curve.request.calibrationOptions
    let routes: [RouteOfAdministration?] = o.routes == .shared ? [nil] : curve.doseRoutes
    let selected: [RouteOfAdministration?] = samples.map { sample in
      guard o.routes == .isolated else { return nil }
      let at = sample.collectedAt!
      return routes.compactMap { $0 }.max {
        curve.contribution(at, $0) < curve.contribution(at, $1)
      }
    }
    isolated = selected
    let amplitude = [.amplitude, .amplitudeAbsorption, .amplitudeClearance, .all].contains(
      parameters)
    let absorption = [.absorption, .amplitudeAbsorption, .clearanceAbsorption, .all].contains(
      parameters)
    let clearance = [.clearance, .amplitudeClearance, .clearanceAbsorption, .all].contains(
      parameters)
    var limits = Array(repeating: 0.0, count: routes.count * 3 + 1)
    let threshold = o.minimumDrugContribution ?? (curve.request.target == .estradiol ? 1 : 5)
    for (n, route) in routes.enumerated() {
      guard
        samples.indices.contains(where: { j in
          (selected[j] == nil || selected[j] == route)
            && curve.contribution(samples[j].collectedAt!, route) >= threshold
              * (o.routes == .isolated ? o.isolationFraction : 1)
        })
      else { continue }
      limits[3 * n] = amplitude ? log(o.maximumAmplitudeFold) : 0
      limits[3 * n + 1] = absorption && (route?.depot ?? true) ? log(o.maximumAbsorptionFold) : 0
      limits[3 * n + 2] = clearance ? log(o.maximumClearanceFold) : 0
    }
    if curve.request.calibration == .fullBayes && amplitude && clusters > 1
      && limits.contains(where: { $0 > 0 })
    {
      limits[limits.count - 1] = 4 * o.fullBayes.driftSdPerYear
    }
    active = limits.indices.filter { limits[$0] > 0 }
    base = FitSnapshot(
      routes: routes, state: limits.map { _ in 0 }, anchor: samples.last?.collectedAt,
      status: .personalized, clusters: clusters, limits: limits)
  }
  func prior(_ i: Int) -> Double {
    i == base.state.count - 1 ? options.fullBayes.driftSdPerYear : options.priorLogSd
  }
  func clamp(_ i: Int, _ x: Double) -> Double { min(base.limits[i], max(-base.limits[i], x)) }
  func residual(_ state: [Double], _ j: Int) -> Double {
    var fit = base
    fit.state = state
    let predicted = fit.predict(curve, samples[j].collectedAt!, isolated: isolated[j])
    return log(samples[j].observed! - curve.request.baseline!) - log(max(1e-100, predicted))
  }
  func loss(_ state: [Double], includePrior: Bool = true) throws -> Double {
    try Task.checkCancellation()
    var value = includePrior ? active.reduce(0.0) { $0 + 0.5 * pow(state[$1] / prior($1), 2) } : 0
    for j in samples.indices {
      let z = residual(state, j) / options.logResidualScale
      value += weights[j] * 2.5 * log(1 + z * z / 4)
    }
    return value
  }

  // Compare independent log-response directions at population parameters before adding priors.
  func independent() throws -> Bool {
    var basis = [[Double]]()
    func norm(_ x: [Double]) -> Double { sqrt(x.reduce(0) { $0 + $1 * $1 }) }
    for i in active {
      try Task.checkCancellation()
      let step = min(1e-5, base.limits[i])
      var state = base.state
      var column = samples.indices.map { j in
        state[i] = step
        let plus = residual(state, j)
        state[i] = -step
        return sqrt(weights[j]) * (plus - residual(state, j)) / (2 * step)
      }
      let initial = norm(column)
      for vector in basis {
        let projection = zip(column, vector).reduce(0.0) { $0 + $1.0 * $1.1 }
        for j in column.indices { column[j] -= projection * vector[j] }
      }
      let length = norm(column)
      guard length.isFinite, length > 1e-6 * max(1, initial) else { return false }
      basis.append(column.map { $0 / length })
    }
    return true
  }
  func evidence() throws -> String? {
    if samples.isEmpty || active.isEmpty {
      return "No informative samples for the selected routes."
    }
    let absorption = [.absorption, .amplitudeAbsorption, .clearanceAbsorption, .all].contains(
      parameters)
    if absorption
      && !samples.contains(where: { sample in
        curve.doseRoutes.contains { $0.depot && curve.contribution(sample.collectedAt!, $0) > 0 }
      })
    {
      return "No depot contribution."
    }
    let minimum = max(
      parameters == .amplitude ? 1 : options.minimumClusters,
      absorption ? options.minimumAbsorptionClusters : 0)
    if base.clusters < max(minimum, active.count) { return "Too few independent samples." }
    return try independent() ? nil : "Samples cannot distinguish the selected parameter effects."
  }
  func population(_ reason: String) -> FitSnapshot {
    var fit = FitSnapshot(
      status: samples.isEmpty ? .noInformativeSamples : .degraded, clusters: base.clusters)
    fit.summary.fallbackReason = reason
    return fit
  }
  func solve() throws -> FitSnapshot {
    let reason = try evidence()
    var problem = self
    if let reason {
      if options.fallback == .reject { throw HRTError.invalidRequest }
      guard options.fallback == .amplitude && !samples.isEmpty else { return population(reason) }
      problem = FitProblem(curve, samples, weights, base.clusters, .amplitude)
      guard !problem.active.isEmpty, base.clusters >= problem.active.count,
        try problem.independent()
      else { return population(reason) }
    }
    var fit = problem.base
    switch method {
    case .mipd: fit.state = try problem.mapFit(options.mipd.iterations)
    case .hybridMipd:
      fit.center = try problem.mapFit(options.hybridMipd.iterations)
      fit.state = try problem.filter(center: fit.center)
    case .ekf, .ouKalman: fit.state = try problem.filter(center: nil)
    case .fullBayes, .mcmc: fit = try problem.posterior()
    default: throw HRTError.invalidRequest
    }
    if fit.summary.converged == false {
      if options.fallback == .reject { throw HRTError.invalidRequest }
      let message = "Posterior diagnostics failed."
      var fallback = population(message)
      if options.fallback == .amplitude {
        var simple = curve
        simple.request.calibration = .mipd
        simple.request.calibrationOptions.parameters = .amplitude
        simple.request.calibrationOptions.fallback = .population
        fallback = try FitProblem(simple, samples, weights, base.clusters, .amplitude).solve()
      }
      fallback.status = .degraded
      fit.summary.estimates = fallback.summary.estimates
      fallback.summary = fit.summary
      fallback.summary.fallbackReason = message
      fallback.summary.driftPerYear = nil
      return fallback
    }
    if reason != nil { fit.status = .degraded }
    fit.summary.fallbackReason = reason
    fit.bound = problem.active.contains {
      $0 % 3 == 0 && $0 < fit.state.count - 1 && abs(fit.state[$0]) >= fit.limits[$0] - 1e-6
    }
    if fit.summary.estimates.isEmpty { fit.summary.estimates = problem.estimates(fit.state) }
    return fit
  }
  func estimates(_ state: [Double], lower: [Double]? = nil, upper: [Double]? = nil)
    -> [ParameterEstimate]
  {
    active.filter { $0 < state.count - 1 }.map { i in
      ParameterEstimate(
        route: base.routes[i / 3], parameter: ["Amplitude", "Absorption", "Clearance"][i % 3],
        multiplier: exp(state[i]), lower: lower.map { exp($0[i]) }, upper: upper.map { exp($0[i]) })
    }
  }
}
