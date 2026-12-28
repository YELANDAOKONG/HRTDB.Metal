import Foundation

public struct StockEntry: Codable, Sendable, Equatable, Identifiable {
  public var id: UUID
  public var recordedAt: Instant
  public var action: StockAction
  public var quantity: Decimal
  public var notes: String?

  public init(
    id: UUID = UUID(),
    recordedAt: Instant = .now,
    action: StockAction,
    quantity: Decimal,
    notes: String? = nil
  ) {
    self.id = id
    self.recordedAt = recordedAt
    self.action = action
    self.quantity = quantity
    self.notes = notes
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case recordedAt = "RecordedAt"
    case action = "Action"
    case quantity = "Quantity"
    case notes = "Notes"
  }
}
