import Foundation

public enum Hormone: String, Codable, CaseIterable, Sendable {
  case estradiol = "Estradiol"
  case testosterone = "Testosterone"
  case cyproteroneAcetate = "CyproteroneAcetate"
  case bicalutamide = "Bicalutamide"
}
