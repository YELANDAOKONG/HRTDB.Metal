import CryptoKit
import Foundation
import HRTDBCryptography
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
  public enum Protection: Sendable {
    case plaintext
    case encrypted(SymmetricKey)
  }
  private let container: ModelContainer
  private let protection: Protection
  private static let manifestKey = "HRTDB"
  private struct Manifest: Codable {
    let revision: UUID
    let version: GeneralVersion
    let records: [String]
    let digest: Data
  }
  public init(inMemory protection: Protection = .plaintext) throws {
    self.protection = protection
    container = try ModelContainer(
      for: StoredRecord.self,
      configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
  }
  public init(url: URL, protection: Protection) throws {
    self.protection = protection
    container = try ModelContainer(
      for: StoredRecord.self, configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
  }
  private func protected(_ data: Data, _ address: String, seal: Bool) throws -> Data {
    switch protection {
    case .plaintext: return data
    case .encrypted(let key):
      guard key.bitCount >= 256 else { throw ProtectionError.invalidLength }
      let material = try EntropyKeyDerivation.deriveKey(
        key, outputLength: 64, info: Data("HRTDB SwiftData Records".utf8))
      let aad = Data(address.utf8)
      return seal
        ? try LayeredEncryption.encrypt(data, key: material, authenticating: aad)
        : try LayeredEncryption.decrypt(data, key: material, authenticating: aad)
    }
  }
  private func read(_ context: ModelContext) throws -> DatabaseRevision {
    let rows = try context.fetch(FetchDescriptor<StoredRecord>())
    if rows.isEmpty { return DatabaseRevision(id: .zero, snapshot: DataSnapshot()) }
    var payloads = [String: Data]()
    for row in rows { payloads[row.address] = row.payload }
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
  public func read() throws -> DatabaseRevision { try read(ModelContext(container)) }
  @discardableResult public func transaction(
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
  @discardableResult public func replace(with snapshot: DataSnapshot, expecting revision: UUID)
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
