import HRTDBDomain

public enum CalibrationMethod: String, Sendable, Codable {
  case none = "None"
  case amplitude = "Amplitude"
  case amplitudeAndAbsorption = "AmplitudeAndAbsorption"
}
