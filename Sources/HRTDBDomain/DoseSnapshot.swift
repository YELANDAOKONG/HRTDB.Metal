import Foundation

public struct DoseSnapshot: Codable, Sendable, Equatable {
  public var medicationId: UUID?
  public var genericName: String
  public var brandName: String?
  public var substanceCode: String?
  public var productCode: String?
  public var dosageForm: String?
  public var isCompounded: Bool
  public var formulation: CompoundInfo?
  public var patchReleaseMcgPerDay: Decimal?
  public var quantity: Decimal?
  public var unit: MedicationDoseUnit?
  public var ingredients: [IngredientDose]

  public init(
    medicationId: UUID? = nil,
    genericName: String,
    brandName: String? = nil,
    substanceCode: String? = nil,
    productCode: String? = nil,
    dosageForm: String? = nil,
    isCompounded: Bool = false,
    formulation: CompoundInfo? = nil,
    patchReleaseMcgPerDay: Decimal? = nil,
    quantity: Decimal? = nil,
    unit: MedicationDoseUnit? = nil,
    ingredients: [IngredientDose] = []
  ) {
    self.medicationId = medicationId
    self.genericName = genericName
    self.brandName = brandName
    self.substanceCode = substanceCode
    self.productCode = productCode
    self.dosageForm = dosageForm
    self.isCompounded = isCompounded
    self.formulation = formulation
    self.patchReleaseMcgPerDay = patchReleaseMcgPerDay
    self.quantity = quantity
    self.unit = unit
    self.ingredients = ingredients
  }

  enum CodingKeys: String, CodingKey {
    case medicationId = "MedicationId"
    case genericName = "GenericName"
    case brandName = "BrandName"
    case substanceCode = "SubstanceCode"
    case productCode = "ProductCode"
    case dosageForm = "DosageForm"
    case isCompounded = "IsCompounded"
    case formulation = "Formulation"
    case patchReleaseMcgPerDay = "PatchReleaseMcgPerDay"
    case quantity = "Quantity"
    case unit = "Unit"
    case ingredients = "Ingredients"
  }
}
