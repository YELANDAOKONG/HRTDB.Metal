import Foundation
import HRTDBDomain
import SwiftData

@Model final class MedicationRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueGenericName: Data = Data()
  var valueBrandName: Data = Data()
  var valueSubstanceCode: Data = Data()
  var valueProductCode: Data = Data()
  var valueDosageForm: Data = Data()
  var valuePatchReleaseMcgPerDay: Data = Data()
  var valueCategory: Data = Data()
  var valueCommonRoutes: Data = Data()
  var valueIsCompounded: Data = Data()
  var valueCompoundInfo: Data = Data()
  var valueNotes: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: Medication, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueGenericName = try codec.encode(record.genericName, "genericName")
    valueBrandName = try codec.encode(record.brandName, "brandName")
    valueSubstanceCode = try codec.encode(record.substanceCode, "substanceCode")
    valueProductCode = try codec.encode(record.productCode, "productCode")
    valueDosageForm = try codec.encode(record.dosageForm, "dosageForm")
    valuePatchReleaseMcgPerDay = try codec.encode(
      record.patchReleaseMcgPerDay, "patchReleaseMcgPerDay")
    valueCategory = try codec.encode(record.category, "category")
    valueCommonRoutes = try codec.encode(record.commonRoutes, "commonRoutes")
    valueIsCompounded = try codec.encode(record.isCompounded, "isCompounded")
    valueCompoundInfo = try codec.encode(record.compoundInfo, "compoundInfo")
    valueNotes = try codec.encode(record.notes, "notes")
  }

  func read(_ codec: FieldCodec) throws -> Medication {
    let record = Medication(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      genericName: try codec.decode(valueGenericName, "genericName"),
      brandName: try codec.decode(valueBrandName, "brandName"),
      substanceCode: try codec.decode(valueSubstanceCode, "substanceCode"),
      productCode: try codec.decode(valueProductCode, "productCode"),
      dosageForm: try codec.decode(valueDosageForm, "dosageForm"),
      patchReleaseMcgPerDay: try codec.decode(valuePatchReleaseMcgPerDay, "patchReleaseMcgPerDay"),
      category: try codec.decode(valueCategory, "category"),
      commonRoutes: try codec.decode(valueCommonRoutes, "commonRoutes"),
      isCompounded: try codec.decode(valueIsCompounded, "isCompounded"),
      compoundInfo: try codec.decode(valueCompoundInfo, "compoundInfo"),
      notes: try codec.decode(valueNotes, "notes")
    )
    return record
  }
}
