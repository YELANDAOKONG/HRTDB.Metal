import Foundation

public enum MedicationDoseUnit: String, Codable, CaseIterable, Sendable {
  case mg = "Mg"
  case mcg = "Mcg"
  case ml = "Ml"
  case gram = "Gram"
  case drops = "Drops"
  case pumps = "Pumps"
  case sachet = "Sachet"
  case tablet = "Tablet"
  case capsule = "Capsule"
  case spray = "Spray"
  case patch = "Patch"
  case implant = "Implant"
  case internationalUnit = "InternationalUnit"
  case vial = "Vial"
  case syringe = "Syringe"
}
