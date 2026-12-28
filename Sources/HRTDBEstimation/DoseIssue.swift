import HRTDBDomain

public enum DoseIssue: String, Sendable, Codable {
  case notAvailableAtCutoff = "NotAvailableAtCutoff"
  case versionUnverifiable = "VersionUnverifiable"
  case unknownOrEstimatedTime = "UnknownOrEstimatedTime"
  case missingDoseSnapshot = "MissingDoseSnapshot"
  case unidentifiedIngredient = "UnidentifiedIngredient"
  case unsupportedPreparationOrRoute = "UnsupportedPreparationOrRoute"
  case unknownOrEstimatedMass = "UnknownOrEstimatedMass"
  case missingSublingualDuration = "MissingSublingualDuration"
  case missingReleaseRate = "MissingReleaseRate"
  case missingOrInvalidWearInterval = "MissingOrInvalidWearInterval"
  case unmatchedRemoval = "UnmatchedRemoval"
  case plannedWearUsed = "PlannedWearUsed"
  case unsupportedGelApplication = "UnsupportedGelApplication"
  case defaultGelAreaUsed = "DefaultGelAreaUsed"
  case experimentalDepotPrior = "ExperimentalDepotPrior"
  case uncertainSublingualExposure = "UncertainSublingualExposure"
  case uncertainLayeredGelExposure = "UncertainLayeredGelExposure"
  case assumedOilVehicle = "AssumedOilVehicle"
}
