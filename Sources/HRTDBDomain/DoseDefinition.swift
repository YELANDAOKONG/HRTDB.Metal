import Foundation

public struct DoseDefinition: Codable, Sendable, Equatable {
  public var medicationId: UUID?
  public var formulation: CompoundInfo?
  public var directIngredients: [IngredientAmount]
  public var device: DeviceContent?
  public var quantity: Decimal?
  public var unit: MedicationDoseUnit?
  public var route: RouteOfAdministration
  public var administration: AdministrationDetails

  public init(
    medicationId: UUID? = nil,
    formulation: CompoundInfo? = nil,
    directIngredients: [IngredientAmount] = [],
    device: DeviceContent? = nil,
    quantity: Decimal? = nil,
    unit: MedicationDoseUnit? = nil,
    route: RouteOfAdministration,
    administration: AdministrationDetails = .init()
  ) {
    self.medicationId = medicationId
    self.formulation = formulation
    self.directIngredients = directIngredients
    self.device = device
    self.quantity = quantity
    self.unit = unit
    self.route = route
    self.administration = administration
  }

  enum CodingKeys: String, CodingKey {
    case medicationId = "MedicationId"
    case formulation = "Formulation"
    case directIngredients = "DirectIngredients"
    case device = "Device"
    case quantity = "Quantity"
    case unit = "Unit"
    case route = "Route"
    case administration = "Administration"
  }
}

extension DoseDefinition {
  public func validate() throws {
    let sources = [
      medicationId != nil, formulation != nil, !directIngredients.isEmpty, device != nil,
    ]
    guard sources.filter({ $0 }).count == 1, medicationId != .zero else {
      throw HRTError.invalidDose
    }
    try administration.validate(for: route)
    if route == .implant || route == .transdermalPatch {
      guard quantity == 1, unit == (route == .implant ? .implant : .patch),
        medicationId != nil || device != nil,
        device?.name.trimmed.isEmpty != true, (device?.loadedMassMg ?? 1) > 0
      else { throw HRTError.invalidDose }
      return
    }
    guard device == nil, unit != .implant, unit != .patch else { throw HRTError.invalidDose }
    if !directIngredients.isEmpty {
      guard quantity == nil, unit == nil,
        directIngredients.allSatisfy({ !$0.name.trimmed.isEmpty && $0.massMg > 0 })
      else { throw HRTError.invalidDose }
    } else {
      guard let quantity, quantity > 0, let unit else { throw HRTError.invalidDose }
      if let formulation {
        try formulation.validate()
        guard !formulation.ingredients.isEmpty, unit != .mg, unit != .mcg,
          formulation.ingredients.allSatisfy({ $0.mass(quantity, unit, formulation) != nil })
        else { throw HRTError.invalidDose }
      }
    }
  }
}
