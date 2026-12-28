import Foundation

public enum GeneralMeasurementType: String, Codable, CaseIterable, Sendable {
  case bloodPressureSystolic = "BloodPressureSystolic"
  case bloodPressureDiastolic = "BloodPressureDiastolic"
  case heartRate = "HeartRate"
  case bloodOxygen = "BloodOxygen"
  case bloodGlucose = "BloodGlucose"
  case bodyTemperature = "BodyTemperature"
  case bodyFatPercentage = "BodyFatPercentage"
  case other = "Other"
}
