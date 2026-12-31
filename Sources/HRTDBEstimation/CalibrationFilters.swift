import Foundation

extension FitProblem {
  func mapFit(_ passes: Int) throws -> [Double] {
    var state = base.state
    var steps = base.limits
    var best = try loss(state)
    for _ in 0..<passes {
      for i in active {
        let current = state[i]
        var selected = current
        for sign in [-1.0, 1.0] {
          state[i] = clamp(i, current + sign * steps[i])
          let value = try loss(state)
          if value < best {
            best = value
            selected = state[i]
          }
        }
        state[i] = selected
        if current == selected { steps[i] *= 0.5 }
      }
    }
    return state
  }
  func filter(center: [Double]?) throws -> [Double] {
    let ou = method != .ekf
    let memory = center == nil ? options.ouKalman.memoryDays : options.hybridMipd.memoryDays
    var state = center ?? base.state
    let indices = center == nil ? active : active.filter { $0 % 3 == 0 }
    let variance = options.priorLogSd * options.priorLogSd
    var covariance = Array(repeating: base.state, count: state.count)
    for i in indices { covariance[i][i] = variance }
    for j in samples.indices {
      try Task.checkCancellation()
      let days = j == 0 ? 0 : samples[j].collectedAt!.hours(since: samples[j - 1].collectedAt!) / 24
      let decay = ou ? exp(-days / memory) : 1
      let noise = ou ? variance * (1 - decay * decay) : pow(options.ekf.processSdPerDay, 2) * days
      for i in indices {
        state[i] = decay * state[i] + (1 - decay) * (center?[i] ?? 0)
        for k in indices { covariance[i][k] *= decay * decay }
        covariance[i][i] += noise
      }
      let innovation = residual(state, j)
      var gradient = base.state
      for i in indices {
        let original = state[i]
        let step = original > 0 ? -1e-5 : 1e-5
        state[i] += step
        gradient[i] = (innovation - residual(state, j)) / step
        state[i] = original
      }
      var cross = base.state
      for i in indices { cross[i] = indices.reduce(0) { $0 + covariance[i][$1] * gradient[$1] } }
      let scale =
        pow(options.logResidualScale, 2) / weights[j]
        + indices.reduce(0.0) { $0 + gradient[$1] * cross[$1] }
      for i in indices {
        state[i] = clamp(i, state[i] + innovation * cross[i] / scale)
        for k in indices { covariance[i][k] -= cross[i] * cross[k] / scale }
      }
    }
    return state
  }
}
