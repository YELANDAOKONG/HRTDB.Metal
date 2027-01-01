import CryptoKit
import Foundation
import HRTDBData
import HRTDBDomain
import SwiftData

@Model final class StoredRecord {
  @Attribute(.unique) var address: String
  var payload: Data
  init(_ address: String, _ payload: Data) {
    self.address = address
    self.payload = payload
  }
}

public struct DatabaseRevision: Sendable {
  public let id: UUID
  public let snapshot: DataSnapshot
}

/// Share a single context per store. Each mutation runs without suspension and
/// commits only after validating the complete graph, including pending edits.
public actor HrtDbContext {
  private let store: RecordStore

  public init() throws {
    store = try RecordStore(url: nil)
  }

  public init(plaintextURL url: URL) throws {
    store = try RecordStore(url: url)
  }

  public func read() throws -> DatabaseRevision { try store.read() }
  @discardableResult public func transaction(
    expecting revision: UUID? = nil,
    _ change: @Sendable (inout DataSnapshot) throws -> Void
  ) throws -> DatabaseRevision {
    try store.transaction(expecting: revision, change)
  }
  /// Import keeps historical snapshots, IDs and timestamps as supplied.
  @discardableResult public func replace(with snapshot: DataSnapshot, expecting revision: UUID)
    throws -> DatabaseRevision
  {
    try store.replace(with: snapshot, expecting: revision)
  }
}

package protocol RecordProtection: Sendable {
  var header: Data { get }
  func transform(_ data: Data, address: String, seal: Bool) throws -> Data
}

/// Owned exclusively by the enclosing database actor.
package struct RecordStore {
  private let container: ModelContainer
  private let protection: (any RecordProtection)?
  private static let manifestKey = "HRTDB"
  private struct Manifest: Codable {
    let revision: UUID
    let version: GeneralVersion
    let records: [String]
    let digest: Data
  }
  fileprivate init(url: URL?) throws {
    protection = nil
    let configuration = url.map { ModelConfiguration(url: $0, cloudKitDatabase: .none) }
      ?? ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    container = try ModelContainer(for: StoredRecord.self, configurations: configuration)
  }

  package init(url: URL, unlock: (Data?) throws -> any RecordProtection) throws {
    let create = !FileManager.default.fileExists(atPath: url.path)
    let fresh = create ? try unlock(nil) : nil
    try Task.checkCancellation()
    container = try ModelContainer(
      for: StoredRecord.self, configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
    let context = ModelContext(container)
    context.autosaveEnabled = false
    let rows = try context.fetch(FetchDescriptor<StoredRecord>())
    if let fresh {
      guard rows.isEmpty else { throw HRTError.conflict }
      protection = fresh
      _ = try store(DataSnapshot(), context)
    } else {
      guard let manifest = rows.first(where: { $0.address == Self.manifestKey }) else {
        throw HRTError.invalidDocument
      }
      protection = try unlock(manifest.payload)
      _ = try decode(rows)
    }
  }

  private func protected(_ data: Data, _ address: String, seal: Bool) throws -> Data {
    guard let protection else { return data }
    let prefix = address == Self.manifestKey ? protection.header : Data()
    if seal {
      return prefix + (try protection.transform(data, address: address, seal: true))
    }
    guard data.starts(with: prefix) else { throw HRTError.invalidDocument }
    return try protection.transform(Data(data.dropFirst(prefix.count)), address: address, seal: false)
  }
  private func read(_ context: ModelContext) throws -> DatabaseRevision {
    try decode(context.fetch(FetchDescriptor<StoredRecord>()))
  }

  private func decode(_ rows: [StoredRecord]) throws -> DatabaseRevision {
    if rows.isEmpty && protection == nil {
      return DatabaseRevision(id: .zero, snapshot: DataSnapshot())
    }
    var payloads = [String: Data]()
    for row in rows {
      guard payloads.updateValue(row.payload, forKey: row.address) == nil else {
        throw HRTError.invalidDocument
      }
    }
    guard let bytes = payloads.removeValue(forKey: Self.manifestKey) else {
      throw HRTError.invalidDocument
    }
    let decoder = JSONDecoder()
    let header = try decoder.decode(
      Manifest.self, from: protected(bytes, Self.manifestKey, seal: false))
    var snapshot = DataSnapshot(generalVersion: header.version)
    var hash = SHA256()
    for address in header.records {
      guard let payload = payloads.removeValue(forKey: address) else {
        throw HRTError.invalidDocument
      }
      hash.update(data: Data(SHA256.hash(data: payload)))
      let data = try protected(payload, address, seal: false)
      func append<T: TrackedRecord>(_ key: WritableKeyPath<DataSnapshot, [T]>) throws {
        let row = try decoder.decode(T.self, from: data)
        guard address == Self.address(row) else { throw HRTError.invalidDocument }
        snapshot[keyPath: key].append(row)
      }
      switch address.split(separator: ":").first {
      case "Profile": try append(\.profiles)
      case "Medication": try append(\.medications)
      case "MedicationLog": try append(\.medicationLogs)
      case "MedicationTemplate": try append(\.medicationTemplates)
      case "MedicationPlan": try append(\.medicationPlans)
      case "InventoryLot": try append(\.inventoryLots)
      case "LabMarker": try append(\.labMarkers)
      case "LabReport": try append(\.labReports)
      case "BodyMeasurementRecord": try append(\.bodyMeasurementRecords)
      case "GeneralMeasurementRecord": try append(\.generalMeasurementRecords)
      case "JournalRecord": try append(\.journalRecords)
      case "Milestone": try append(\.milestones)
      case "MedicalEvent": try append(\.medicalEvents)
      case "SymptomDefinition": try append(\.symptomDefinitions)
      case "SymptomRecord": try append(\.symptomRecords)
      case "Attachment": try append(\.attachments)
      case "EstimationPreference": try append(\.estimationPreferences)
      case "PersonalPkModel": try append(\.personalPkModels)
      default: throw HRTError.invalidDocument
      }
    }
    guard payloads.isEmpty, Data(hash.finalize()) == header.digest else {
      throw HRTError.invalidDocument
    }
    try snapshot.validate()
    return .init(id: header.revision, snapshot: snapshot)
  }
  private static func address<T: TrackedRecord>(_ record: T) -> String {
    String(describing: T.self) + ":" + record.id.uuidString
  }
  package func read() throws -> DatabaseRevision { try read(ModelContext(container)) }
  @discardableResult package func transaction(
    expecting revision: UUID? = nil,
    _ change: @Sendable (inout DataSnapshot) throws -> Void
  ) throws -> DatabaseRevision {
    let context = ModelContext(container)
    context.autosaveEnabled = false
    let previous = try read(context)
    guard revision == nil || revision == previous.id else { throw HRTError.conflict }
    var snapshot = previous.snapshot
    try change(&snapshot)
    try snapshot.prepare(previous.snapshot)
    return try store(snapshot, context)
  }
  /// Import keeps historical snapshots, IDs and timestamps as supplied.
  @discardableResult package func replace(with snapshot: DataSnapshot, expecting revision: UUID)
    throws -> DatabaseRevision
  {
    let context = ModelContext(container)
    context.autosaveEnabled = false
    let previous = try read(context)
    guard previous.id == revision else { throw HRTError.conflict }
    try snapshot.validateModelHistory(previous.snapshot)
    return try store(snapshot, context)
  }
  private func store(_ snapshot: DataSnapshot, _ context: ModelContext) throws -> DatabaseRevision {
    try snapshot.validate()
    try snapshot.validateForStorage()
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    let existing = try context.fetch(FetchDescriptor<StoredRecord>())
    var remaining = Dictionary(uniqueKeysWithValues: existing.map { ($0.address, $0) })
    var keys = [String]()
    var hash = SHA256()
    func put(_ address: String, _ bytes: Data) throws -> Data {
      if let row = remaining.removeValue(forKey: address) {
        if try protected(row.payload, address, seal: false) != bytes {
          row.payload = try protected(bytes, address, seal: true)
        }
        return row.payload
      }
      let payload = try protected(bytes, address, seal: true)
      context.insert(StoredRecord(address, payload))
      return payload
    }
    func save<T: TrackedRecord>(_ records: [T]) throws {
      for row in records {
        let address = Self.address(row)
        keys.append(address)
        let payload = try put(address, encoder.encode(row))
        hash.update(data: Data(SHA256.hash(data: payload)))
      }
    }
    try save(snapshot.profiles)
    try save(snapshot.medications)
    try save(snapshot.medicationLogs)
    try save(snapshot.medicationTemplates)
    try save(snapshot.medicationPlans)
    try save(snapshot.inventoryLots)
    try save(snapshot.labMarkers)
    try save(snapshot.labReports)
    try save(snapshot.bodyMeasurementRecords)
    try save(snapshot.generalMeasurementRecords)
    try save(snapshot.journalRecords)
    try save(snapshot.milestones)
    try save(snapshot.medicalEvents)
    try save(snapshot.symptomDefinitions)
    try save(snapshot.symptomRecords)
    try save(snapshot.attachments)
    try save(snapshot.estimationPreferences)
    try save(snapshot.personalPkModels)
    let header = Manifest(
      revision: UUID(), version: snapshot.generalVersion, records: keys,
      digest: Data(hash.finalize()))
    _ = try put(Self.manifestKey, encoder.encode(header))
    for row in remaining.values { context.delete(row) }
    try Task.checkCancellation()
    try context.save()
    return .init(id: header.revision, snapshot: snapshot)
  }
}
