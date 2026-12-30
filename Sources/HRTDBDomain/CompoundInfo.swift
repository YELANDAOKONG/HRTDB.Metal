import Foundation

public struct CompoundInfo: Codable, Sendable, Equatable {
  public var form: PreparationForm?
  public var formName: String?
  public var vehicle: VehicleType?
  public var vehicleOrBase: String?
  public var notes: String?
  public var gramsPerPump: Decimal?
  public var mlPerPump: Decimal?
  public var gramsPerSachet: Decimal?
  public var containerVolumeMl: Decimal?
  public var containerWeightGrams: Decimal?
  public var ingredients: [ActiveIngredient]

  public init(
    form: PreparationForm? = nil,
    formName: String? = nil,
    vehicle: VehicleType? = nil,
    vehicleOrBase: String? = nil,
    notes: String? = nil,
    gramsPerPump: Decimal? = nil,
    mlPerPump: Decimal? = nil,
    gramsPerSachet: Decimal? = nil,
    containerVolumeMl: Decimal? = nil,
    containerWeightGrams: Decimal? = nil,
    ingredients: [ActiveIngredient] = []
  ) {
    self.form = form
    self.formName = formName
    self.vehicle = vehicle
    self.vehicleOrBase = vehicleOrBase
    self.notes = notes
    self.gramsPerPump = gramsPerPump
    self.mlPerPump = mlPerPump
    self.gramsPerSachet = gramsPerSachet
    self.containerVolumeMl = containerVolumeMl
    self.containerWeightGrams = containerWeightGrams
    self.ingredients = ingredients
  }

  enum CodingKeys: String, CodingKey {
    case form = "Form"
    case formName = "FormName"
    case vehicle = "Vehicle"
    case vehicleOrBase = "VehicleOrBase"
    case notes = "Notes"
    case gramsPerPump = "GramsPerPump"
    case mlPerPump = "MlPerPump"
    case gramsPerSachet = "GramsPerSachet"
    case containerVolumeMl = "ContainerVolumeMl"
    case containerWeightGrams = "ContainerWeightGrams"
    case ingredients = "Ingredients"
  }
}
