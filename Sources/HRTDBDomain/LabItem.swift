import Foundation

public struct LabItem: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var reportId: UUID
  public var markerId: UUID
  public var value: Decimal?
  public var unit: LabUnit?
  public var sourceLine: String?
  public var reportedValue: String?
  public var reportedUnit: String?
  public var referenceRangeText: String?
  public var assayMethod: String?
  public var detectionLimit: Decimal?
  public var quantificationLimit: Decimal?
  public var calibrationReview: CalibrationReview
  public var reviewedAt: Instant?
  public var reviewNotes: String?
  public var refRangeLow: Decimal?
  public var refRangeHigh: Decimal?
  public var isAbnormal: Bool?
  public var notes: String?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    reportId: UUID,
    markerId: UUID,
    value: Decimal? = nil,
    unit: LabUnit? = nil,
    sourceLine: String? = nil,
    reportedValue: String? = nil,
    reportedUnit: String? = nil,
    referenceRangeText: String? = nil,
    assayMethod: String? = nil,
    detectionLimit: Decimal? = nil,
    quantificationLimit: Decimal? = nil,
    calibrationReview: CalibrationReview = .unreviewed,
    reviewedAt: Instant? = nil,
    reviewNotes: String? = nil,
    refRangeLow: Decimal? = nil,
    refRangeHigh: Decimal? = nil,
    isAbnormal: Bool? = nil,
    notes: String? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.reportId = reportId
    self.markerId = markerId
    self.value = value
    self.unit = unit
    self.sourceLine = sourceLine
    self.reportedValue = reportedValue
    self.reportedUnit = reportedUnit
    self.referenceRangeText = referenceRangeText
    self.assayMethod = assayMethod
    self.detectionLimit = detectionLimit
    self.quantificationLimit = quantificationLimit
    self.calibrationReview = calibrationReview
    self.reviewedAt = reviewedAt
    self.reviewNotes = reviewNotes
    self.refRangeLow = refRangeLow
    self.refRangeHigh = refRangeHigh
    self.isAbnormal = isAbnormal
    self.notes = notes
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case reportId = "ReportId"
    case markerId = "MarkerId"
    case value = "Value"
    case unit = "Unit"
    case sourceLine = "SourceLine"
    case reportedValue = "ReportedValue"
    case reportedUnit = "ReportedUnit"
    case referenceRangeText = "ReferenceRangeText"
    case assayMethod = "AssayMethod"
    case detectionLimit = "DetectionLimit"
    case quantificationLimit = "QuantificationLimit"
    case calibrationReview = "CalibrationReview"
    case reviewedAt = "ReviewedAt"
    case reviewNotes = "ReviewNotes"
    case refRangeLow = "RefRangeLow"
    case refRangeHigh = "RefRangeHigh"
    case isAbnormal = "IsAbnormal"
    case notes = "Notes"
  }
}
