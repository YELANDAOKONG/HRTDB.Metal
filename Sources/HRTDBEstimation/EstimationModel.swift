import HRTDBDomain

public enum EstimationModel: String, Sendable, Codable {
  case dualDepot = "DualDepot"
  case singleDepot = "SingleDepot"
  case dualDepotWithLayeredGel = "DualDepotWithLayeredGel"
}
