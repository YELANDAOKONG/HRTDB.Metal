import Foundation

// Match the seeded System.Random subtractive sequence for reproducible estimator comparisons.
private struct CalibrationRandom {
  private let modulus = Int(Int32.max)
  private var buffer = Array(repeating: 0, count: 56)
  private var a = 0, b = 21
  init(_ seed: Int) {
    var previous = 161_803_398 - seed
    buffer[55] = previous
    var next = 1
    for i in 1..<55 {
      let index = (21 * i) % 55
      buffer[index] = next
      next = Int(Int32(truncatingIfNeeded: previous - next))
      if next < 0 { next += modulus }
      previous = buffer[index]
    }
    for _ in 0..<4 {
      for i in 1...55 {
        let difference = Int(Int32(truncatingIfNeeded: buffer[i] - buffer[1 + (i + 30) % 55]))
        buffer[i] = difference < 0 ? difference + modulus : difference
      }
    }
  }
  mutating func uniform() -> Double {
    a = a % 55 + 1
    b = b % 55 + 1
    var value = buffer[a] - buffer[b]
    if value == modulus { value -= 1 }
    if value < 0 { value += modulus }
    buffer[a] = value
    return Double(value) * (1 / Double(modulus))
  }
  mutating func gaussian() -> Double {
    let radius = sqrt(-2 * log(1 - uniform()))
    return radius * cos(2 * Double.pi * uniform())
  }
}

extension FitProblem {
  func posterior() throws -> FitSnapshot {
    var draws = [[Double]]()
    var mass = [Double]()
    var fit = base
    if method == .fullBayes {
      let o = options.fullBayes
      var rng = CalibrationRandom(o.seed)
      for _ in 0..<o.draws {
        var state = base.state
        for i in active {
          repeat {
            try Task.checkCancellation()
            state[i] = rng.gaussian() * prior(i)
          } while abs(state[i]) > base.limits[i]
        }
        draws.append(state)
        mass.append(try loss(state, includePrior: false))
      }
      let minimum = mass.min()!
      mass = mass.map { exp(minimum - $0) }
      let effective = pow(mass.reduce(0, +), 2) / mass.reduce(0) { $0 + $1 * $1 }
      fit.summary.effectiveSamples = effective
      fit.summary.converged = effective >= 20
    } else {
      let o = options.mcmc
      var rng = CalibrationRandom(o.seed)
      var accepted = [0, 0]
      for chain in 0..<2 {
        var state = base.state
        for i in active { state[i] = clamp(i, chain == 0 ? -prior(i) : prior(i)) }
        var current = try loss(state)
        for n in (-o.warmup)..<o.draws {
          try Task.checkCancellation()
          var proposal = state
          for i in active { proposal[i] += rng.gaussian() * o.proposalSd }
          if active.allSatisfy({ abs(proposal[$0]) <= base.limits[$0] }) {
            let value = try loss(proposal)
            if log(rng.uniform()) < current - value {
              state = proposal
              current = value
              if n >= 0 { accepted[chain] += 1 }
            }
          }
          if n >= 0 { draws.append(state) }
        }
      }
      mass = Array(repeating: 1, count: draws.count)
      let r = active.map { rHat(draws, $0) }.max()!
      fit.summary.acceptanceRate = Double(accepted.reduce(0, +)) / Double(draws.count)
      fit.summary.maximumRHat = r.isFinite ? r : nil
      fit.summary.converged = r <= 1.1 && accepted.allSatisfy { $0 > 0 }
    }
    let total = mass.reduce(0, +)
    let tail = (1 - options.credibleMass) / 2
    var lower = base.state
    var upper = base.state
    for i in active {
      try Task.checkCancellation()
      let order = draws.indices.sorted { draws[$0][i] < draws[$1][i] }
      fit.state[i] = order.reduce(0.0) { $0 + draws[$1][i] * mass[$1] } / total
      func quantile(_ probability: Double) -> Double {
        var cumulative = 0.0
        for j in order {
          cumulative += mass[j]
          if cumulative >= probability * total { return draws[j][i] }
        }
        return draws[order.last!][i]
      }
      lower[i] = quantile(tail)
      upper[i] = quantile(1 - tail)
    }
    fit.summary.estimates = estimates(fit.state, lower: lower, upper: upper)
    if base.limits.last! > 0 { fit.summary.driftPerYear = fit.state.last }
    return fit
  }
  private func rHat(_ draws: [[Double]], _ i: Int) -> Double {
    let n = draws.count / 2
    let a = draws.prefix(n).map { $0[i] }
    let b = draws.suffix(n).map { $0[i] }
    let first = a.reduce(0, +) / Double(n)
    let second = b.reduce(0, +) / Double(n)
    let sumA = a.reduce(0.0) { $0 + pow($1 - first, 2) }
    let sumB = b.reduce(0.0) { $0 + pow($1 - second, 2) }
    let within = (sumA + sumB) / Double(2 * (n - 1))
    return within == 0 ? .infinity : sqrt(1 - 1 / Double(n) + pow(first - second, 2) / (2 * within))
  }
}
