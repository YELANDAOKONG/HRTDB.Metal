import HRTDBDomain

public struct ConcentrationInput: Sendable {
  public let asOf: Instant
  public let bodyWeightKg: Double
  public let medicationLogs: [MedicationLog]
  public let weightHistory: [BodyMeasurementRecord]
  public let labReports: [LabReport]

  public init(
    asOf: Instant, bodyWeightKg: Double, medicationLogs: [MedicationLog],
    labReports: [LabReport] = [], weightHistory: [BodyMeasurementRecord] = []
  ) {
    self.asOf = asOf
    self.bodyWeightKg = bodyWeightKg
    self.medicationLogs = medicationLogs
    self.weightHistory = weightHistory
    self.labReports = labReports
  }
}
