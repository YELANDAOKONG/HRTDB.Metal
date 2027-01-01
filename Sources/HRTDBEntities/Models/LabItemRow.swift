import Foundation
import HRTDBDomain
import SwiftData

@Model final class LabItemRow {
  var owner: LabReportRow?
  var position: Int = 0
  var valueId: UUID?
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var markerLink: LabMarkerRow?
  var storedValue: Data = Data()
  var valueUnit: Data = Data()
  var valueSourceLine: Data = Data()
  var valueReportedValue: Data = Data()
  var valueReportedUnit: Data = Data()
  var valueReferenceRangeText: Data = Data()
  var valueAssayMethod: Data = Data()
  var valueDetectionLimit: Data = Data()
  var valueQuantificationLimit: Data = Data()
  var valueCalibrationReview: Data = Data()
  var valueReviewedAt: Data = Data()
  var valueReviewNotes: Data = Data()
  var valueRefRangeLow: Data = Data()
  var valueRefRangeHigh: Data = Data()
  var valueIsAbnormal: Data = Data()
  var valueNotes: Data = Data()

  init() {}

  func write(_ record: LabItem, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueId = record.id
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    markerLink = try graph.find(LabMarkerRow.self, record.markerId)
    storedValue = try codec.encode(record.value, "value")
    valueUnit = try codec.encode(record.unit, "unit")
    valueSourceLine = try codec.encode(record.sourceLine, "sourceLine")
    valueReportedValue = try codec.encode(record.reportedValue, "reportedValue")
    valueReportedUnit = try codec.encode(record.reportedUnit, "reportedUnit")
    valueReferenceRangeText = try codec.encode(record.referenceRangeText, "referenceRangeText")
    valueAssayMethod = try codec.encode(record.assayMethod, "assayMethod")
    valueDetectionLimit = try codec.encode(record.detectionLimit, "detectionLimit")
    valueQuantificationLimit = try codec.encode(record.quantificationLimit, "quantificationLimit")
    valueCalibrationReview = try codec.encode(record.calibrationReview, "calibrationReview")
    valueReviewedAt = try codec.encode(record.reviewedAt, "reviewedAt")
    valueReviewNotes = try codec.encode(record.reviewNotes, "reviewNotes")
    valueRefRangeLow = try codec.encode(record.refRangeLow, "refRangeLow")
    valueRefRangeHigh = try codec.encode(record.refRangeHigh, "refRangeHigh")
    valueIsAbnormal = try codec.encode(record.isAbnormal, "isAbnormal")
    valueNotes = try codec.encode(record.notes, "notes")
  }

  func read(_ codec: FieldCodec) throws -> LabItem {
    let record = LabItem(
      id: try required(valueId),
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      reportId: try required(owner?.key),
      markerId: try required(markerLink?.key),
      value: try codec.decode(storedValue, "value"),
      unit: try codec.decode(valueUnit, "unit"),
      sourceLine: try codec.decode(valueSourceLine, "sourceLine"),
      reportedValue: try codec.decode(valueReportedValue, "reportedValue"),
      reportedUnit: try codec.decode(valueReportedUnit, "reportedUnit"),
      referenceRangeText: try codec.decode(valueReferenceRangeText, "referenceRangeText"),
      assayMethod: try codec.decode(valueAssayMethod, "assayMethod"),
      detectionLimit: try codec.decode(valueDetectionLimit, "detectionLimit"),
      quantificationLimit: try codec.decode(valueQuantificationLimit, "quantificationLimit"),
      calibrationReview: try codec.decode(valueCalibrationReview, "calibrationReview"),
      reviewedAt: try codec.decode(valueReviewedAt, "reviewedAt"),
      reviewNotes: try codec.decode(valueReviewNotes, "reviewNotes"),
      refRangeLow: try codec.decode(valueRefRangeLow, "refRangeLow"),
      refRangeHigh: try codec.decode(valueRefRangeHigh, "refRangeHigh"),
      isAbnormal: try codec.decode(valueIsAbnormal, "isAbnormal"),
      notes: try codec.decode(valueNotes, "notes")
    )
    return record
  }
}
