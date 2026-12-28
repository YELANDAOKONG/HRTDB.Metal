import HRTDBDomain

public enum AbsorptionDiagnostic: String, Sendable, Codable {
  case notRequested = "NotRequested"
  case noInformativeSamples = "NoInformativeSamples"
  case tooFewIndependentSamples = "TooFewIndependentSamples"
  case noDepotContribution = "NoDepotContribution"
  case searchBoundReached = "SearchBoundReached"
  case broadSupport = "BroadSupport"
  case multipleSupportedRegions = "MultipleSupportedRegions"
  case amplitudeAtBound = "AmplitudeAtBound"
  case identified = "Identified"
}
