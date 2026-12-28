import Foundation

public enum MedicalEventType: String, Codable, CaseIterable, Sendable {
  case other = "Other"
  case surgery = "Surgery"
  case gonadectomy = "Gonadectomy"
  case therapyStarted = "TherapyStarted"
  case therapyPaused = "TherapyPaused"
  case therapyResumed = "TherapyResumed"
  case regimenChanged = "RegimenChanged"
  case therapyStopped = "TherapyStopped"
}
