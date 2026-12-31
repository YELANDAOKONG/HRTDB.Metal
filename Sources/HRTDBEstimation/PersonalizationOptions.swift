import Foundation
import HRTDBDomain

public enum CalibrationHistory: String, Sendable, Codable {
  case retrospective = "Retrospective"
  case forward = "Forward"
}

public enum RouteStrategy: String, Sendable, Codable {
  case shared = "Shared"
  case isolated = "Isolated"
  case independent = "Independent"
}

public enum FitFallback: String, Sendable, Codable {
  case amplitude = "Amplitude"
  case population = "Population"
  case reject = "Reject"
}

public enum FitParameters: String, Sendable, Codable {
  case amplitude = "Amplitude"
  case amplitudeClearance = "AmplitudeClearance"
  case amplitudeAbsorption = "AmplitudeAbsorption"
  case all = "All"
  case clearance = "Clearance"
  case absorption = "Absorption"
  case clearanceAbsorption = "ClearanceAbsorption"
}

public struct MipdOptions: Sendable, Equatable {
  public var iterations: Int = 32
  public init() {}
  var valid: Bool { (1...200).contains(iterations) }
}

public struct HybridMipdOptions: Sendable, Equatable {
  public var iterations: Int = 32
  public var memoryDays: Double = 60
  public init() {}
  var valid: Bool { (1...200).contains(iterations) && (0.01...10000).contains(memoryDays) }
}

public struct EkfOptions: Sendable, Equatable {
  public var processSdPerDay: Double = 0.02
  public init() {}
  var valid: Bool { (0...1).contains(processSdPerDay) }
}

public struct OuKalmanOptions: Sendable, Equatable {
  public var memoryDays: Double = 60
  public init() {}
  var valid: Bool { (0.01...10000).contains(memoryDays) }
}

public struct FullBayesOptions: Sendable, Equatable {
  public var draws: Int = 2048
  public var seed: Int = 42
  public var driftSdPerYear: Double = 0.1
  public init() {}
  var valid: Bool {
    (64...100000).contains(draws) && (0...2_147_483_647).contains(seed)
      && (0...2).contains(driftSdPerYear)
  }
}

public struct McmcOptions: Sendable, Equatable {
  public var draws: Int = 2000
  public var warmup: Int = 500
  public var seed: Int = 42
  public var proposalSd: Double = 0.12
  public var maxEvaluations: Int = 100000
  public init() {}
  var valid: Bool {
    (64...100000).contains(draws) && (0...50000).contains(warmup)
      && (0...2_147_483_647).contains(seed) && (0.001...2).contains(proposalSd)
      && (128...500000).contains(maxEvaluations)
  }
}

public struct CpaInteractionOptions: Sendable, Equatable {
  public var applyEstradiolAmplitudeToCpa: Bool = false
  public var applyCpaInhibitionToEstradiol: Bool = false
  public var maximumInhibition: Double = 0.20
  public var halfMaxNgPerMl: Double = 50
  public var hillExponent: Double = 1
  public init() {}
  var valid: Bool {
    (0..<1).contains(maximumInhibition) && halfMaxNgPerMl > 0 && halfMaxNgPerMl.isFinite
      && hillExponent > 0 && hillExponent <= 10
  }
}
