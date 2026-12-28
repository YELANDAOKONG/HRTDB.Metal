import Foundation

public struct HormoneMass: Codable, Sendable, Equatable {
  public var parentCode: String
  public var molecularWeight: Decimal
  public var parentMolecularWeight: Decimal

  public init(
    parentCode: String,
    molecularWeight: Decimal,
    parentMolecularWeight: Decimal
  ) {
    self.parentCode = parentCode
    self.molecularWeight = molecularWeight
    self.parentMolecularWeight = parentMolecularWeight
  }

  enum CodingKeys: String, CodingKey {
    case parentCode = "ParentCode"
    case molecularWeight = "MolecularWeight"
    case parentMolecularWeight = "ParentMolecularWeight"
  }
}
