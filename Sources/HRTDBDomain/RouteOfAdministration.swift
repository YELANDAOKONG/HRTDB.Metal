import Foundation

public enum RouteOfAdministration: String, Codable, CaseIterable, Sendable {
  case oral = "Oral"
  case sublingual = "Sublingual"
  case buccal = "Buccal"
  case transdermalPatch = "TransdermalPatch"
  case transdermalGel = "TransdermalGel"
  case intramuscularInjection = "IntramuscularInjection"
  case subcutaneousInjection = "SubcutaneousInjection"
  case vaginal = "Vaginal"
  case rectal = "Rectal"
  case intranasal = "Intranasal"
  case implant = "Implant"
  case unspecifiedInjection = "UnspecifiedInjection"
}
