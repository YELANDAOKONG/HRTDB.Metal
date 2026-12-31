public enum CalibrationMethod: String, Sendable, Codable {
  case none = "None"
  case amplitude = "Amplitude"
  case amplitudeAndAbsorption = "AmplitudeAndAbsorption"
  case mipd = "Mipd"
  case hybridMipd = "HybridMipd"
  case ekf = "Ekf"
  case ouKalman = "OuKalman"
  case fullBayes = "FullBayes"
  case mcmc = "Mcmc"
  case profile = "Profile"
}
