import Foundation

public struct PkParameter: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var modelId: UUID
  public var name: String
  public var unit: String?
  public var shape: ParameterShape
  public var rows: Int32
  public var columns: Int32
  public var values: [PkParameterValue]

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    modelId: UUID,
    name: String,
    unit: String? = nil,
    shape: ParameterShape = .scalar,
    rows: Int32 = 1,
    columns: Int32 = 1,
    values: [PkParameterValue] = []
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.modelId = modelId
    self.name = name
    self.unit = unit
    self.shape = shape
    self.rows = rows
    self.columns = columns
    self.values = values
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case modelId = "ModelId"
    case name = "Name"
    case unit = "Unit"
    case shape = "Shape"
    case rows = "Rows"
    case columns = "Columns"
    case values = "Values"
  }
}

extension PkParameter {
  public var isValid: Bool {
    guard !name.isEmpty, name == name.trimmed, unit?.trimmed.isEmpty != true, rows > 0, columns > 0,
      shape != .scalar || rows == 1, shape == .matrix || columns == 1, let first = values.first
    else { return false }
    var frames: [Instant?: Set<Int64>] = [:]
    for cell in values {
      guard (cell.at == nil) == (first.at == nil), cell.row >= 0, cell.row < rows, cell.column >= 0,
        cell.column < columns,
        !cell.value.isNaN,
        frames[cell.at, default: []].insert(Int64(cell.row) * Int64(columns) + Int64(cell.column))
          .inserted
      else { return false }
    }
    return frames.values.allSatisfy { $0.count == Int(rows) * Int(columns) }
  }
}
