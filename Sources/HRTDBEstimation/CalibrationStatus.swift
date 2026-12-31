import HRTDBDomain

public enum CalibrationStatus: String, Sendable, Codable {
  case notRequested = "NotRequested"
  case noInformativeSamples = "NoInformativeSamples"
  case amplitudeFitted = "AmplitudeFitted"
  case absorptionNotIdentifiable = "AbsorptionNotIdentifiable"
  case amplitudeAndAbsorptionFitted = "AmplitudeAndAbsorptionFitted"
  case personalized = "Personalized"
  case degraded = "Degraded"
}
