import HRTDBDomain

public enum LabDisposition: String, Sendable, Codable {
  case used = "Used"
  case notRequested = "NotRequested"
  case notAvailableAtCutoff = "NotAvailableAtCutoff"
  case versionUnverifiable = "VersionUnverifiable"
  case unknownCollectionTime = "UnknownCollectionTime"
  case unknownOrInvalidReportTime = "UnknownOrInvalidReportTime"
  case excludedByReview = "ExcludedByReview"
  case nonQuantitativeResult = "NonQuantitativeResult"
  case unsupportedUnit = "UnsupportedUnit"
  case atOrBelowBaseline = "AtOrBelowBaseline"
  case incompleteDoseHistory = "IncompleteDoseHistory"
  case insufficientDrugContribution = "InsufficientDrugContribution"
  case mismatchedReport = "MismatchedReport"
  case unsupportedSpecimen = "UnsupportedSpecimen"
  case mixedRouteExposure = "MixedRouteExposure"
}
