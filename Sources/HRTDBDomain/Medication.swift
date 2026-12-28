import Foundation

public struct Medication: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var genericName: String
  public var brandName: String?
  public var substanceCode: String?
  public var productCode: String?
  public var dosageForm: String?
  public var patchReleaseMcgPerDay: Decimal?
  public var category: MedicationCategory
  public var commonRoutes: [RouteOfAdministration]
  public var isCompounded: Bool
  public var compoundInfo: CompoundInfo?
  public var notes: String?

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    genericName: String,
    brandName: String? = nil,
    substanceCode: String? = nil,
    productCode: String? = nil,
    dosageForm: String? = nil,
    patchReleaseMcgPerDay: Decimal? = nil,
    category: MedicationCategory,
    commonRoutes: [RouteOfAdministration] = [],
    isCompounded: Bool = false,
    compoundInfo: CompoundInfo? = nil,
    notes: String? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.genericName = genericName
    self.brandName = brandName
    self.substanceCode = substanceCode
    self.productCode = productCode
    self.dosageForm = dosageForm
    self.patchReleaseMcgPerDay = patchReleaseMcgPerDay
    self.category = category
    self.commonRoutes = commonRoutes
    self.isCompounded = isCompounded
    self.compoundInfo = compoundInfo
    self.notes = notes
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case genericName = "GenericName"
    case brandName = "BrandName"
    case substanceCode = "SubstanceCode"
    case productCode = "ProductCode"
    case dosageForm = "DosageForm"
    case patchReleaseMcgPerDay = "PatchReleaseMcgPerDay"
    case category = "Category"
    case commonRoutes = "CommonRoutes"
    case isCompounded = "IsCompounded"
    case compoundInfo = "CompoundInfo"
    case notes = "Notes"
  }
}
