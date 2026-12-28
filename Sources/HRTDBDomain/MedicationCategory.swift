import Foundation

public enum MedicationCategory: String, Codable, CaseIterable, Sendable {
  case estrogen = "Estrogen"
  case progestogen = "Progestogen"
  case antiandrogen = "Antiandrogen"
  case fiveAlphaReductaseInhibitor = "FiveAlphaReductaseInhibitor"
  case serm = "Serm"
  case gnrhAgonist = "GnrhAgonist"
  case gnrhAntagonist = "GnrhAntagonist"
  case unspecifiedGnrhTherapy = "UnspecifiedGnrhTherapy"
  case androgen = "Androgen"
  case other = "Other"
}
