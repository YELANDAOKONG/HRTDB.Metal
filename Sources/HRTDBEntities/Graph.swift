import CryptoKit
import Foundation
import HRTDBData
import HRTDBDomain
import SwiftData

protocol IndexedRow {
  var lookup: Data? { get }
}

extension MedicationLogRow: IndexedRow {}
extension LabReportRow: IndexedRow {}
extension LabMarkerRow: IndexedRow {}
extension SymptomDefinitionRow: IndexedRow {}

protocol EntityRow: PersistentModel {
  associatedtype Record: TrackedRecord
  var key: UUID { get }
  init(key: UUID)
  func write(_ record: Record, _ codec: FieldCodec, _ graph: WriteGraph) throws
  func read(_ codec: FieldCodec) throws -> Record
}

@Model final class StoreManifest {
  @Attribute(.unique) var slot: Int = 1
  var payload: Data
  init(_ payload: Data) { self.payload = payload }
}

// The protected manifest authenticates order, relationship endpoints and clear query columns.
struct Manifest: Codable {
  struct Entry: Codable {
    let id: UUID
    var digest: Data
    var metadataDigest: Data?
    let profile: UUID?
    let day: String?
    let lookup: Data?

    init<R: EntityRow>(_ row: R, digest: Data) {
      id = row.key
      self.digest = digest
      let log = row as? MedicationLogRow
      profile = log?.profileLink?.key
      day = log?.day
      lookup = (row as? IndexedRow)?.lookup
    }
  }
  var revision: UUID
  let version: GeneralVersion
  var tables: [String: [Entry]] = [:]

  static func digest<T: Encodable>(_ record: T) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return try Data(SHA256.hash(data: encoder.encode(record)))
  }
}

struct StoreReader {
  let context: ModelContext
  let manifest: Manifest
  let protection: (any RecordProtection)?

  func rows<R: EntityRow>(
    _ type: R.Type, _ descriptor: FetchDescriptor<R>,
    matching: (Manifest.Entry) -> Bool = { _ in true }
  ) throws -> [R.Record] {
    let name = String(describing: R.Record.self)
    var found = [UUID: R]()
    for row in try context.fetch(descriptor) {
      guard found.updateValue(row, forKey: row.key) == nil else { throw HRTError.invalidDocument }
    }
    let result = try (manifest.tables[name] ?? []).filter(matching).map { entry -> R.Record in
      let row = try required(found.removeValue(forKey: entry.id))
      let codec = FieldCodec(protection: protection, address: name + "/" + entry.id.uuidString)
      let record = try row.read(codec)
      guard try Manifest.digest(record) == entry.digest else { throw HRTError.invalidDocument }
      return record
    }
    guard found.isEmpty else { throw HRTError.invalidDocument }
    return result
  }

  func all<R: EntityRow>(_ type: R.Type) throws -> [R.Record] {
    try rows(type, FetchDescriptor<R>())
  }
}

// Parents are synchronized first. Children use the same ModelContext and commit atomically.
final class WriteGraph {
  let context: ModelContext
  let protection: (any RecordProtection)?
  let previous: Manifest
  var manifest: Manifest
  private var links = [ObjectIdentifier: [UUID: any PersistentModel]]()

  init(reader: StoreReader, version: GeneralVersion) {
    context = reader.context
    protection = reader.protection
    previous = reader.manifest
    manifest = Manifest(revision: UUID(), version: version)
  }

  func find<R: EntityRow>(_ type: R.Type, _ id: UUID?) throws -> R? {
    guard let id else { return nil }
    return try required(links[ObjectIdentifier(type)]?[id] as? R)
  }

  func sync<R: EntityRow>(_ type: R.Type, _ records: [R.Record]) throws {
    let name = String(describing: R.Record.self)
    let old = Dictionary(
      uniqueKeysWithValues: (previous.tables[name] ?? []).map { ($0.id, $0.digest) })
    var existing = [UUID: R]()
    for row in try context.fetch(FetchDescriptor<R>()) {
      guard existing.updateValue(row, forKey: row.key) == nil else {
        throw HRTError.invalidDocument
      }
    }
    var current = [UUID: any PersistentModel]()
    var entries = [Manifest.Entry]()
    for record in records {
      guard current[record.id] == nil else { throw HRTError.invalidDocument }
      let found = existing.removeValue(forKey: record.id)
      let row = found ?? R(key: record.id)
      if found == nil { context.insert(row) }
      let digest = try Manifest.digest(record)
      if found == nil || old[record.id] != digest {
        let codec = FieldCodec(protection: protection, address: name + "/" + record.id.uuidString)
        try row.write(record, codec, self)
      }
      current[record.id] = row
      var entry = Manifest.Entry(row, digest: digest)
      if let attachment = row as? AttachmentRow {
        let codec = FieldCodec(protection: protection, address: name + "/" + record.id.uuidString)
        entry.metadataDigest = try Manifest.digest(attachment.metadata(codec))
      }
      entries.append(entry)
    }
    for row in existing.values { context.delete(row) }
    links[ObjectIdentifier(type)] = current
    manifest.tables[name] = entries
  }
}
