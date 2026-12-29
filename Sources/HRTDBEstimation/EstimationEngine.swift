import Foundation
import HRTDBDomain

/// An immutable dispatch table. Each family of algorithms defines its own input and output.
public struct EstimationEngine<Input: Sendable, Output: Sendable>: Sendable {
  public typealias Algorithm =
    @Sendable (EstimationPreference, PersonalPkModel?, Input) throws -> Output
  private let algorithms: [String: Algorithm]

  public init(algorithms: [String: Algorithm]) {
    self.algorithms = algorithms
  }

  public func run(_ preference: EstimationPreference, model: PersonalPkModel? = nil, input: Input)
    throws -> Output
  {
    guard preference.profileId != .zero, preference.archivedAt == nil, preference.hasValidSettings,
      preference.matches(model), model?.hasValidDefinition != false,
      model?.routeAdjustments.allSatisfy({ $0.modelId == model?.id && $0.hasValidSettings })
        != false,
      let algorithm = algorithms[preference.algorithmId]
    else { throw HRTError.invalidRequest }
    return try algorithm(preference, model, input)
  }
}
