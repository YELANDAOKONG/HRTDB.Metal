import Foundation

public enum CalibrationReview: String, Codable, CaseIterable, Sendable {
  case unreviewed = "Unreviewed"
  case reviewed = "Reviewed"
  case excluded = "Excluded"
}
