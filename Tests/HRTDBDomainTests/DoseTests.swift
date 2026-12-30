import Foundation
import HRTDBDomain
import Testing

private let ingredient = ActiveIngredient(
  substanceName: "Estradiol", substanceCode: "E2", strength: 1, perUnit: .gram, isPercent: true)
private func drug(_ formula: CompoundInfo? = nil) -> Medication {
  .init(
    profileId: UUID(), genericName: "Estradiol", substanceCode: "E2", productCode: "Product",
    category: .estrogen, compoundInfo: formula)
}
struct ActiveIngredientTests {
  @Test func label() {
    #expect(ingredient.milligramsPerUnit == 10)
    var label = ingredient
    label.isPercent = false
    #expect(label.milligramsPerUnit == 1)
  }
}
struct CompoundInfoTests {
  @Test func boundary() throws {
    try CompoundInfo().validate()
    var f = CompoundInfo(ingredients: [
      ingredient, .init(substanceName: "B", strength: 990, perUnit: .gram),
      .init(substanceName: "C", strength: 50, perUnit: .ml),
    ])
    try f.validate()
    f.ingredients[1].strength += 0.001
    #expect(throws: HRTError.invalidDose) { try f.validate() }
  }
  @Test(arguments: [MedicationDoseUnit.mg, .mcg, .pumps, .tablet]) func badBase(
    _ unit: MedicationDoseUnit
  ) {
    var x = ingredient
    x.perUnit = unit
    #expect(throws: HRTError.invalidDose) { try CompoundInfo(ingredients: [x]).validate() }
  }
  @Test func badPackage() {
    for key in [
      \CompoundInfo.gramsPerPump, \.mlPerPump, \.gramsPerSachet, \.containerVolumeMl,
      \.containerWeightGrams,
    ] {
      var f = CompoundInfo()
      f[keyPath: key] = 0
      #expect(throws: HRTError.invalidDose) { try f.validate() }
    }
  }
}
struct DoseSnapshotTests {
  @Test func directMass() throws {
    var m = drug(.init(ingredients: [ingredient]))
    m.compoundInfo?.ingredients[0].substanceCode = nil
    let s = try DoseSnapshot.capture(m, quantity: 500, unit: .mcg)
    #expect(s.productCode == "Product")
    #expect(s.ingredients[0].code == "E2")
    #expect(s.ingredients[0].compoundMassMg == 0.5)
    #expect(s.ingredients[0].activeEquivalentMg == 0.5)
    let clear = try s.withDose(nil, unit: nil)
    #expect(clear.ingredients[0].compoundMassMg == nil)
    #expect(clear.ingredients[0].conversion == s.ingredients[0].conversion)
    #expect(s.quantity == 500)
  }
  @Test func history() throws {
    var s = try DoseSnapshot.capture(drug(), quantity: 1, unit: .mg)
    s.ingredients[0].conversion = .init(
      parentCode: "E2", molecularWeight: 3, parentMolecularWeight: 2)
    let updated = try s.withDose(6, unit: .mg)
    #expect(updated.ingredients[0].activeEquivalentMg == 4)
    #expect(s.ingredients[0].activeEquivalentMg == 1)
  }
  @Test func mixed() throws {
    let m = drug(
      .init(
        gramsPerPump: 2,
        ingredients: [ingredient, .init(substanceName: "B", strength: 3, perUnit: .gram)]))
    let s = try DoseSnapshot.capture(m, quantity: 2, unit: .pumps)
    #expect(s.ingredients.map(\.compoundMassMg) == [40, 12])
    #expect(s.ingredients[1].code == nil)
    for unit in [MedicationDoseUnit.mg, .mcg] {
      #expect(throws: HRTError.invalidDose) { try s.withDose(1, unit: unit) }
    }
  }
  @Test func device() throws {
    var m = drug()
    m.patchReleaseMcgPerDay = 50
    let s = try DoseSnapshot.capture(m, quantity: 1, unit: .patch)
    #expect(s.patchReleaseMcgPerDay == 50)
    #expect(s.ingredients[0].compoundMassMg == nil)
    m.compoundInfo = .init(ingredients: [
      .init(substanceName: "Estradiol", strength: 4, perUnit: .patch)
    ])
    #expect(
      try DoseSnapshot.capture(m, quantity: 1, unit: .patch).ingredients[0].compoundMassMg == 4)
  }
  @Test func invalidQuantity() {
    for (q, u) in [
      (Decimal?.none, MedicationDoseUnit.mg as MedicationDoseUnit?), (1, nil), (0, .mg), (-1, .mg),
    ] {
      #expect(throws: HRTError.invalidDose) {
        try DoseSnapshot.capture(drug(), quantity: q, unit: u)
      }
    }
    #expect(throws: HRTError.invalidDose) {
      try DoseSnapshot.capture(drug(.init(gramsPerPump: -1)), quantity: nil, unit: nil)
    }
  }
}
struct MedicationLogTests {
  @Test func direct() throws {
    var log = MedicationLog(
      profileId: UUID(), date: try LocalDate("2026-01-01"), route: .transdermalGel)
    let f = CompoundInfo(gramsPerSachet: 2, containerWeightGrams: 60, ingredients: [ingredient])
    #expect(throws: HRTError.invalidDose) {
      try log.captureDirectDose(f, quantity: 1, unit: .pumps)
    }
    #expect(throws: HRTError.invalidDose) { try log.captureDirectDose([]) }
    #expect(throws: HRTError.invalidDose) {
      try log.captureDirectDose([.init(name: "", massMg: 1)])
    }
    try log.captureDirectDose(f, quantity: 2, unit: .sachet)
    #expect(log.snapshot?.ingredients.first?.compoundMassMg == 40)
    try log.captureDirectDose([.init(name: "Unspecified", massMg: 2)])
    #expect(log.dose == nil)
    #expect(log.snapshot?.ingredients[0].activeEquivalentMg == nil)
    #expect(throws: HRTError.invalidReference) {
      try log.linkSchedule(
        .init(
          profileId: log.profileId, planDoseId: UUID(), scheduledAt: .now,
          dose: .init(medicationId: UUID(), quantity: 1, unit: .mg, route: .oral)))
    }
    log.inventoryLotId = UUID()
    #expect(throws: HRTError.invalidDose) {
      try log.captureDirectDose([.init(name: "A", massMg: 1)])
    }
  }
  @Test(arguments: MedicationStatus.allCases) func statuses(_ status: MedicationStatus) throws {
    let m = drug()
    var log = MedicationLog(
      profileId: m.profileId, medicationId: m.id, date: try LocalDate("2026-04-01"), dose: 1,
      doseUnit: .mg, route: .oral)
    try log.captureDose(m)
    log.status = status
    try log.captureDose(m)
    #expect((log.snapshot != nil) == (status == .completed))
    #expect(throws: HRTError.invalidReference) { try log.captureDose(drug()) }
  }
}
