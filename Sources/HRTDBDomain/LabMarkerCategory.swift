import Foundation

public enum LabMarkerCategory: String, Codable, CaseIterable, Sendable {
  case sexHormones = "SexHormones"
  case gonadotropins = "Gonadotropins"
  case pituitaryHormones = "PituitaryHormones"
  case thyroid = "Thyroid"
  case bloodCount = "BloodCount"
  case liverFunction = "LiverFunction"
  case kidneyFunction = "KidneyFunction"
  case lipids = "Lipids"
  case glucoseMetabolism = "GlucoseMetabolism"
  case other = "Other"
}
