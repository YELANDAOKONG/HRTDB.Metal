import Foundation

public enum EstimationTarget: String, Codable, CaseIterable, Sendable {
  case estradiol = "Estradiol"
  case testosterone = "Testosterone"
  case cyproteroneAcetate = "CyproteroneAcetate"
  case bicalutamide = "Bicalutamide"
}
