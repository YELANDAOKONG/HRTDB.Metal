import Foundation

extension ActiveIngredient {
  public var milligramsPerUnit: Decimal { isPercent ? strength * 10 : strength }
  func mass(_ q: Decimal, _ u: MedicationDoseUnit, _ f: CompoundInfo) -> Decimal? {
    let factor: Decimal?
    switch (u, perUnit) {
    case _ where u == perUnit: factor = 1
    case (.pumps, .gram): factor = f.gramsPerPump
    case (.pumps, .ml): factor = f.mlPerPump
    case (.sachet, .gram): factor = f.gramsPerSachet
    default: factor = nil
    }
    return factor.map { q * $0 * milligramsPerUnit }
  }
}
extension CompoundInfo {
  public func validate() throws {
    guard
      [gramsPerPump, mlPerPump, gramsPerSachet, containerVolumeMl, containerWeightGrams].compactMap(
        { $0 }).allSatisfy({ $0 > 0 })
    else { throw HRTError.invalidDose }
    var total: Decimal = 0
    for i in ingredients {
      guard !i.substanceName.trimmed.isEmpty, i.strength > 0, i.perUnit != .mg, i.perUnit != .mcg,
        !i.isPercent || [.gram, .ml].contains(i.perUnit)
      else { throw HRTError.invalidDose }
      if i.perUnit == .gram { total += i.milligramsPerUnit }
    }
    guard total <= 1000 else { throw HRTError.invalidDose }
  }
}
extension IngredientDose {
  static func make(_ name: String, _ code: String?, _ mg: Decimal?, _ factor: HormoneMass?) throws
    -> Self
  {
    .init(
      name: name, code: code, compoundMassMg: mg, conversion: factor,
      activeEquivalentMg: try mg.flatMap { try factor?.parentMassMg($0) })
  }
}
extension DoseSnapshot {
  fileprivate init(product p: Medication) {
    self.init(
      medicationId: p.id, genericName: p.genericName, brandName: p.brandName,
      substanceCode: p.substanceCode, productCode: p.productCode, dosageForm: p.dosageForm,
      isCompounded: p.isCompounded, formulation: p.compoundInfo,
      patchReleaseMcgPerDay: p.patchReleaseMcgPerDay)
  }
  public static func capture(_ product: Medication, quantity: Decimal?, unit: MedicationDoseUnit?)
    throws -> Self
  {
    try Self(product: product).withDose(quantity, unit: unit)
  }
  public func withDose(_ amount: Decimal?, unit u: MedicationDoseUnit?) throws -> Self {
    guard (amount == nil) == (u == nil), (amount ?? 1) > 0 else { throw HRTError.invalidDose }
    try formulation?.validate()
    let items = formulation?.ingredients ?? []
    if medicationId == nil {
      if formulation == nil {
        guard amount == nil, quantity == nil, unit == nil, !ingredients.isEmpty,
          ingredients.allSatisfy({ !$0.name.trimmed.isEmpty && ($0.compoundMassMg ?? 0) > 0 })
        else { throw HRTError.invalidDose }
        return self
      }
      guard let u, ![MedicationDoseUnit.mg, .mcg, .patch, .implant].contains(u), !items.isEmpty
      else { throw HRTError.invalidDose }
    }
    let direct = u == .mg ? amount : u == .mcg ? amount.map { $0 / 1000 } : nil
    guard direct == nil || items.count <= 1 else { throw HRTError.invalidDose }
    var copy = self
    copy.quantity = amount
    copy.unit = u
    copy.ingredients = try (0..<max(1, items.count)).map { index in
      let item = items.isEmpty ? nil : items[index]
      let code = item?.substanceCode ?? (items.count <= 1 ? substanceCode : nil)
      var mg = direct
      if mg == nil, let formulation, let amount, let u { mg = item?.mass(amount, u, formulation) }
      guard medicationId != nil || mg != nil else { throw HRTError.invalidDose }
      let factor =
        index < ingredients.count ? ingredients[index].conversion : HormoneMass.find(code)
      return try .make(item?.substanceName ?? genericName, code, mg, factor)
    }
    return copy
  }
}
extension MedicationLog {
  package var removal: Bool { eventType == .patchRemoved || eventType == .implantRemoved }
  package func requireDirect() throws {
    guard inventoryLotId == nil, medicationId == nil, planDoseId == nil, startEventId == nil,
      status == .completed, eventType == .administration, route != .implant,
      route != .transdermalPatch
    else { throw HRTError.invalidDose }
  }
  public mutating func linkSchedule(_ s: ScheduledDose) throws {
    guard profileId == s.profileId, s.medicationId != .zero,
      medicationId == nil || medicationId == s.medicationId,
      snapshot == nil || snapshot?.medicationId != nil
    else { throw HRTError.invalidReference }
    medicationId = s.medicationId
    planDoseId = s.planDoseId
    scheduledAt = s.scheduledAt
    scheduledDose = s.quantity
    scheduledDoseUnit = s.unit
    route = s.route
  }
  public mutating func captureDirectDose(_ amounts: [IngredientAmount]) throws {
    try requireDirect()
    guard !amounts.isEmpty else { throw HRTError.invalidDose }
    let items = try amounts.map { a in
      guard a.massMg > 0, !a.name.trimmed.isEmpty else { throw HRTError.invalidDose }
      return try IngredientDose.make(a.name, a.code, a.massMg, .find(a.code))
    }
    snapshot = DoseSnapshot(
      genericName: items.map(\.name).joined(separator: " / "),
      substanceCode: items.count == 1 ? items[0].code : nil, ingredients: items)
    dose = nil
    doseUnit = nil
    isDoseUnknown = false
  }
  public mutating func captureDirectDose(
    _ f: CompoundInfo, quantity: Decimal, unit: MedicationDoseUnit
  ) throws {
    try requireDirect()
    snapshot = try DoseSnapshot(
      genericName: f.ingredients.map(\.substanceName).joined(separator: " / "),
      substanceCode: f.ingredients.count == 1 ? f.ingredients[0].substanceCode : nil, formulation: f
    ).withDose(quantity, unit: unit)
    dose = quantity
    doseUnit = unit
    isDoseUnknown = false
  }
  public mutating func captureDose(_ product: Medication?) throws {
    guard let p = product else {
      try requireDirect()
      guard let snapshot, snapshot.medicationId == nil, !isDoseUnknown else {
        throw HRTError.invalidDose
      }
      self.snapshot = try snapshot.withDose(dose, unit: doseUnit)
      return
    }
    guard p.profileId == profileId, p.id == medicationId else { throw HRTError.invalidReference }
    guard status == .completed, !removal else {
      snapshot = nil
      return
    }
    let original: DoseSnapshot
    if let snapshot, snapshot.medicationId == p.id {
      original = snapshot
    } else {
      original = DoseSnapshot(product: p)
    }
    snapshot = try original.withDose(dose, unit: doseUnit)
    if eventType == .patchApplied, patchReleaseMcgPerDay == nil {
      patchReleaseMcgPerDay = snapshot?.patchReleaseMcgPerDay
    }
  }
}
