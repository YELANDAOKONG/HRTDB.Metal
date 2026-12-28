import Foundation

public enum GeneralMeasurementUnit: String, Codable, CaseIterable, Sendable {
  case mmhg = "Mmhg"
  case kPa = "KPa"
  case beatsPerMinute = "BeatsPerMinute"
  case celsius = "Celsius"
  case fahrenheit = "Fahrenheit"
  case percentage = "Percentage"
  case mmolPerL = "MmolPerL"
  case mgPerDl = "MgPerDl"
}
