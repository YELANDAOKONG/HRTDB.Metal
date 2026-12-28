import Foundation

public struct InventoryLot: TrackedRecord {
  public var id: UUID
  public var createdAt: Instant
  public var updatedAt: Instant
  public var archivedAt: Instant?
  public var profileId: UUID
  public var medicationId: UUID
  public var batchNumber: String?
  public var expiresOn: LocalDate?
  public var openedOn: LocalDate?
  public var unit: MedicationDoseUnit
  public var lowStockThreshold: Decimal?
  public var entries: [StockEntry]

  public init(
    id: UUID = UUID(),
    createdAt: Instant = .now,
    updatedAt: Instant = .now,
    archivedAt: Instant? = nil,
    profileId: UUID,
    medicationId: UUID,
    batchNumber: String? = nil,
    expiresOn: LocalDate? = nil,
    openedOn: LocalDate? = nil,
    unit: MedicationDoseUnit,
    lowStockThreshold: Decimal? = nil,
    entries: [StockEntry] = []
  ) {
    self.id = id
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.archivedAt = archivedAt
    self.profileId = profileId
    self.medicationId = medicationId
    self.batchNumber = batchNumber
    self.expiresOn = expiresOn
    self.openedOn = openedOn
    self.unit = unit
    self.lowStockThreshold = lowStockThreshold
    self.entries = entries
  }

  enum CodingKeys: String, CodingKey {
    case id = "Id"
    case createdAt = "CreatedAt"
    case updatedAt = "UpdatedAt"
    case archivedAt = "ArchivedAt"
    case profileId = "ProfileId"
    case medicationId = "MedicationId"
    case batchNumber = "BatchNumber"
    case expiresOn = "ExpiresOn"
    case openedOn = "OpenedOn"
    case unit = "Unit"
    case lowStockThreshold = "LowStockThreshold"
    case entries = "Entries"
  }
}
extension UUID {
  package static let zero = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
}
extension InventoryLot {
  public var remaining: Decimal {
    get throws {
      var ids = Set<UUID>()
      var balance: Decimal = 0
      for e in entries {
        guard e.id != .zero, ids.insert(e.id).inserted, e.recordedAt.ticks > 0,
          e.quantity > 0 || (e.quantity == 0 && e.action == .recount)
        else { throw HRTError.invalidStock }
        switch e.action {
        case .receipt: balance += e.quantity
        case .recount: balance = e.quantity
        case .use, .loss: balance -= e.quantity
        }
        guard balance >= 0 else { throw HRTError.invalidStock }
      }
      return balance
    }
  }
  public var isLow: Bool {
    get throws { try lowStockThreshold.map { try remaining <= $0 } ?? false }
  }
  public mutating func record(_ entry: StockEntry) throws {
    if entries.contains(entry) { return }
    var copy = self
    copy.entries.append(entry)
    _ = try copy.remaining
    self = copy
  }
}
