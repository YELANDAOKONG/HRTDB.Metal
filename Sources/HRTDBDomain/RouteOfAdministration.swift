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

extension RouteOfAdministration {
  public var category: RouteCategory {
    switch self {
    case .intramuscularInjection, .subcutaneousInjection, .unspecifiedInjection: .injection
    case .oral: .oral
    case .sublingual: .sublingual
    case .buccal: .buccal
    case .transdermalPatch: .transdermalPatch
    case .transdermalGel: .transdermalGel
    case .vaginal: .vaginal
    case .rectal: .rectal
    case .intranasal: .intranasal
    case .implant: .implant
    }
  }
  public var isInjection: Bool { category == .injection }
  public var isSpecifiedInjection: Bool { isInjection && self != .unspecifiedInjection }
}
