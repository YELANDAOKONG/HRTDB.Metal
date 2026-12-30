import Foundation

public struct AdministrationDetails: Codable, Sendable, Equatable {
  public var site: AdministrationSite?
  public var gel: GelDetails?
  public var sublingual: SublingualDetails?
  public var patch: PatchDetails?

  public init(
    site: AdministrationSite? = nil,
    gel: GelDetails? = nil,
    sublingual: SublingualDetails? = nil,
    patch: PatchDetails? = nil
  ) {
    self.site = site
    self.gel = gel
    self.sublingual = sublingual
    self.patch = patch
  }

  enum CodingKeys: String, CodingKey {
    case site = "Site"
    case gel = "Gel"
    case sublingual = "Sublingual"
    case patch = "Patch"
  }
}

extension AdministrationDetails {
  public func validate(for route: RouteOfAdministration) throws {
    guard site?.description?.trimmed.isEmpty != true else { throw HRTError.invalidDose }
    if let gel {
      guard route == .transdermalGel, gel != GelDetails(), (gel.areaCm2 ?? 1) > 0,
        (gel.washAfterHours ?? 0) >= 0,
        gel.productName == nil
          || (gel.coApplied != nil && gel.productName?.trimmed.isEmpty == false)
      else { throw HRTError.invalidDose }
    }
    if let patch {
      guard route == .transdermalPatch, patch != PatchDetails(), (patch.releaseMcgPerDay ?? 1) > 0,
        (patch.plannedWearHours ?? 1) > 0
      else { throw HRTError.invalidDose }
    }
    if let sublingual {
      guard route == .sublingual, sublingual.durationMinutes > 0 else { throw HRTError.invalidDose }
    }
  }
}
