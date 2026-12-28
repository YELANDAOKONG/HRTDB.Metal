import Foundation
import HRTDBCatalog
import HRTDBDomain
import Testing

struct BuiltInMedicationCatalogTests {
  @Test(arguments: ["德补", "德補", "泰补", "国补"]) func regions(_ alias: String) {
    let entries = BuiltInMedicationCatalog.search(alias)
    let market = alias == "泰补" ? "TH" : alias == "国补" ? "CN" : "DE"
    #expect(entries.count == (market == "DE" ? 2 : 1))
    #expect(entries.allSatisfy { $0.labelMarket == market })
  }
  @Test func aliases() {
    #expect(
      BuiltInMedicationCatalog.search(" PROGYNOVA ").filter { $0.route == .oral }
        == BuiltInMedicationCatalog.search("补佳乐"))
    #expect(
      BuiltInMedicationCatalog.search(" ev ").contains { $0.code == "progynon-depot-10-mg-per-ml" })
    #expect(BuiltInMedicationCatalog.find("Progynova") == nil)
    #expect(BuiltInMedicationCatalog.search("nonexistent-product").isEmpty)
    #expect(Set(BuiltInMedicationCatalog.entries.map(\.code)).count == 117)
  }
  @Test(arguments: BuiltInMedicationCatalog.entries.map(\.code)) func product(_ code: String) throws
  {
    let item = try #require(BuiltInMedicationCatalog.find(code))
    var a = item.createMedication(profileId: UUID())
    let b = item.createMedication(profileId: a.profileId)
    #expect(a.id != b.id)
    a.compoundInfo?.ingredients = []
    #expect(b.compoundInfo == item.formulation)
    #expect(b.commonRoutes == [item.route])
    #expect(b.patchReleaseMcgPerDay == item.patchReleaseMcgPerDay)
    #expect(!item.formulation.ingredients.isEmpty)
    try item.formulation.validate()
  }
}
