import Foundation

public enum MedicationStatus: String, Codable, CaseIterable, Sendable {
  case completed = "Completed"
  case missed = "Missed"
  case skipped = "Skipped"
  case deferred = "Deferred"
  case cancelled = "Cancelled"
}
