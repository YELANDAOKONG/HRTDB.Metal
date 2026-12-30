public enum RouteCategory: String, Codable, Sendable, CaseIterable {
  case oral = "Oral"
  case sublingual = "Sublingual"
  case buccal = "Buccal"
  case transdermalPatch = "TransdermalPatch"
  case transdermalGel = "TransdermalGel"
  case injection = "Injection"
  case vaginal = "Vaginal"
  case rectal = "Rectal"
  case intranasal = "Intranasal"
  case implant = "Implant"
}
