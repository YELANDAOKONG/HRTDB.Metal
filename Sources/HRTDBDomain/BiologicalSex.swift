import Foundation

public enum BiologicalSex: String, Codable, CaseIterable, Sendable {
  case male = "Male"
  case female = "Female"
  case intersex = "Intersex"
}
