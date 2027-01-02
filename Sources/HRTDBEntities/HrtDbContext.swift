import Foundation
import HRTDBData
import HRTDBDomain
import SwiftData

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

/// Owned exclusively by the enclosing database actor.
package struct RecordStore {
  let container: ModelContainer
  let protection: (any RecordProtection)?
  private static let manifestKey = "HRTDB"
  fileprivate init(url: URL?) throws {
    protection = nil
    let configuration =
      url.map { ModelConfiguration(url: $0, cloudKitDatabase: .none) }
      ?? ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    container = try ModelContainer(for: Schema(StoreSchema.types), configurations: [configuration])
  }

  package init(url: URL, unlock: (Data?) throws -> any RecordProtection) throws {
    let create = !FileManager.default.fileExists(atPath: url.path)
    let fresh = create ? try unlock(nil) : nil
    try Task.checkCancellation()
    container = try ModelContainer(
      for: Schema(StoreSchema.types),
      configurations: [ModelConfiguration(url: url, cloudKitDatabase: .none)])
    let context = ModelContext(container)
    context.autosaveEnabled = false
    let rows = try context.fetch(FetchDescriptor<StoreManifest>())
    if let fresh {
      guard rows.isEmpty else { throw HRTError.conflict }
      protection = fresh
      _ = try store(DataSnapshot(), emptyReader(context))
    } else {
      guard let manifest = rows.first else {
        throw HRTError.invalidDocument
      }
      protection = try unlock(manifest.payload)
      _ = try StoreSchema.read(reader(context), includeAttachments: false)
    }
  }

  private func protected(_ data: Data, _ address: String, seal: Bool) throws -> Data {
    guard let protection else { return data }
    let prefix = address == Self.manifestKey ? protection.header : Data()
    if seal {
      return prefix + (try protection.transform(data, address: address, seal: true))
    }
    guard data.starts(with: prefix) else { throw HRTError.invalidDocument }
    return try protection.transform(
      Data(data.dropFirst(prefix.count)), address: address, seal: false)
  }
  private func emptyReader(_ context: ModelContext) -> StoreReader {
    StoreReader(
      context: context, manifest: Manifest(revision: .zero, version: .init()),
      protection: protection)
  }

  func reader(_ context: ModelContext) throws -> StoreReader {
    let rows = try context.fetch(FetchDescriptor<StoreManifest>())
    if rows.isEmpty && protection == nil { return emptyReader(context) }
    guard rows.count == 1, let row = rows.first, row.slot == 1 else {
      throw HRTError.invalidDocument
    }
    let bytes = try protected(row.payload, Self.manifestKey, seal: false)
    let manifest = try JSONDecoder().decode(Manifest.self, from: bytes)
    return StoreReader(context: context, manifest: manifest, protection: protection)
  }

  private func read(_ reader: StoreReader) throws -> DatabaseRevision {
    try .init(id: reader.manifest.revision, snapshot: StoreSchema.read(reader))
  }

  package func read() throws -> DatabaseRevision { try read(reader(ModelContext(container))) }
  @discardableResult package func transaction(
    expecting revision: UUID? = nil,
    _ change: @Sendable (inout DataSnapshot) throws -> Void
  ) throws -> DatabaseRevision {
    let context = ModelContext(container)
    context.autosaveEnabled = false
    let current = try reader(context)
    let previous = try read(current)
    guard revision == nil || revision == previous.id else { throw HRTError.conflict }
    var snapshot = previous.snapshot
    try change(&snapshot)
    try snapshot.prepare(previous.snapshot)
    return try store(snapshot, current)
  }
  /// Import keeps historical snapshots, IDs and timestamps as supplied.
  @discardableResult package func replace(with snapshot: DataSnapshot, expecting revision: UUID)
    throws -> DatabaseRevision
  {
    let context = ModelContext(container)
    context.autosaveEnabled = false
    let current = try reader(context)
    let previous = try read(current)
    guard previous.id == revision else { throw HRTError.conflict }
    try snapshot.validateModelHistory(previous.snapshot)
    return try store(snapshot, current)
  }
  private func store(_ snapshot: DataSnapshot, _ current: StoreReader) throws -> DatabaseRevision {
    try snapshot.validate()
    try snapshot.validateForStorage()
    let graph = WriteGraph(reader: current, version: snapshot.generalVersion)
    try StoreSchema.write(snapshot, to: graph)
    try commit(graph.manifest, in: current.context)
    return .init(id: graph.manifest.revision, snapshot: snapshot)
  }

  func commit(_ manifest: Manifest, in context: ModelContext) throws {
    let bytes = try protected(JSONEncoder().encode(manifest), Self.manifestKey, seal: true)
    if let row = try context.fetch(FetchDescriptor<StoreManifest>()).first {
      row.payload = bytes
    } else {
      context.insert(StoreManifest(bytes))
    }
    try Task.checkCancellation()
    try context.save()
  }
}

extension HrtDbContext {
  public func revisionID() throws -> UUID {
    try store.revisionID()
  }

  public func medicationLogs(profileId: UUID, from: LocalDate, through: LocalDate) throws
    -> [MedicationLog]
  {
    try store.medicationLogs(profileId: profileId, from: from, through: through)
  }

  public func attachmentMetadata() throws -> [AttachmentMetadata] {
    try store.attachmentMetadata()
  }

  public func attachment(id: UUID) throws -> Attachment? {
    try store.attachment(id: id)
  }

  public func activeEstimationPreference(profileId: UUID, targetId: String) throws
    -> EstimationPreference?
  {
    try store.activeEstimationPreference(profileId: profileId, targetId: targetId)
  }

  public func personalPkModel(seriesId: UUID, revision: Int32) throws -> PersonalPkModel? {
    try store.personalPkModel(seriesId: seriesId, revision: revision)
  }

  public func labMarker(profileId: UUID?, code: String) throws -> LabMarker? {
    try store.labMarker(profileId: profileId, code: code)
  }

  public func symptomDefinition(profileId: UUID, name: String) throws -> SymptomDefinition? {
    try store.symptomDefinition(profileId: profileId, name: name)
  }

  public func medicationLog(profileId: UUID, sourceApp: String, externalId: String) throws
    -> MedicationLog?
  {
    try store.medicationLog(profileId: profileId, sourceApp: sourceApp, externalId: externalId)
  }

  public func labReport(profileId: UUID, sourceApp: String, externalId: String) throws -> LabReport?
  {
    try store.labReport(profileId: profileId, sourceApp: sourceApp, externalId: externalId)
  }

  public func updateMedicationLogNotes(id: UUID, notes: String?, expecting revision: UUID) throws
    -> UUID
  {
    try store.updateMedicationLogNotes(id: id, notes: notes, expecting: revision)
  }
}
