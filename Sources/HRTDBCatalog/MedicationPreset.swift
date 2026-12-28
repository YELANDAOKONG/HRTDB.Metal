import Foundation
import HRTDBDomain

public struct MedicationPreset: Codable, Sendable, Equatable {
  public var code: String
  public var substanceCode: String?
  public var genericName: String
  public var category: MedicationCategory
  public var brandName: String
  public var dosageForm: String
  public var route: RouteOfAdministration
  public var formulation: CompoundInfo
  public var patchReleaseMcgPerDay: Decimal?
  public var labelMarket: String
  public var labelSource: URL
  public var aliases: [String]

  public init(
    code: String,
    substanceCode: String? = nil,
    genericName: String,
    category: MedicationCategory,
    brandName: String,
    dosageForm: String,
    route: RouteOfAdministration,
    formulation: CompoundInfo,
    patchReleaseMcgPerDay: Decimal? = nil,
    labelMarket: String,
    labelSource: URL,
    aliases: [String] = []
  ) {
    self.code = code
    self.substanceCode = substanceCode
    self.genericName = genericName
    self.category = category
    self.brandName = brandName
    self.dosageForm = dosageForm
    self.route = route
    self.formulation = formulation
    self.patchReleaseMcgPerDay = patchReleaseMcgPerDay
    self.labelMarket = labelMarket
    self.labelSource = labelSource
    self.aliases = aliases
  }

  enum CodingKeys: String, CodingKey {
    case code = "Code"
    case substanceCode = "SubstanceCode"
    case genericName = "GenericName"
    case category = "Category"
    case brandName = "BrandName"
    case dosageForm = "DosageForm"
    case route = "Route"
    case formulation = "Formulation"
    case patchReleaseMcgPerDay = "PatchReleaseMcgPerDay"
    case labelMarket = "LabelMarket"
    case labelSource = "LabelSource"
    case aliases = "Aliases"
  }
}
