import Foundation
import HRTDBDomain

extension MedicationPreset {
  public func createMedication(profileId: UUID) -> Medication {
    .init(
      profileId: profileId, genericName: genericName, brandName: brandName,
      substanceCode: substanceCode, dosageForm: dosageForm,
      patchReleaseMcgPerDay: patchReleaseMcgPerDay, category: category, commonRoutes: [route],
      compoundInfo: formulation)
  }
}
public enum BuiltInMedicationCatalog {
  public static let entries: [MedicationPreset] = resource("Products", bundle: .module)
  public static func find(_ code: String) -> MedicationPreset? {
    entries.first { $0.code.normalized == code.normalized }
  }
  public static func search(_ query: String) -> [MedicationPreset] {
    let q = query.normalized
    if q.isEmpty { return entries }
    let code = MedicationCatalog.find(q)?.code
    return entries.filter { item in
      item.code.normalized == q
        || ([item.brandName, item.genericName] + item.aliases).contains {
          $0.normalized.contains(q)
        } || (code != nil && item.formulation.ingredients.contains { $0.substanceCode == code })
    }
  }
}
