import CryptoKit
import Foundation
import HRTDBCryptography
import HRTDBData
import HRTDBDomain
import HRTDBEntities

/// Share one actor per file. Keychain access and key retention belong to the app.
public actor EncryptedDatabase {
  public enum StoreError: Error { case closed, incompatibleStore }
  private var store: RecordStore?

  private init(url: URL, credentials: DataEncryptionCredentials) throws {
    store = try RecordStore(url: url) { try StoreCipher(credentials, manifest: $0) }
  }

  /// Creates a new store or authenticates records and metadata. Attachment bodies are verified on demand.
  public static func open(url: URL, credentials: DataEncryptionCredentials) async throws
    -> EncryptedDatabase
  {
    try Task.checkCancellation()
    guard url.isFileURL else { throw StoreError.incompatibleStore }
    switch credentials {
    case .password(let password) where password.isEmpty: throw ProtectionError.invalidLength
    case .key(let key) where key.bitCount < 256: throw ProtectionError.invalidLength
    default: break
    }
    return try EncryptedDatabase(url: url, credentials: credentials)
  }

  /// Releases the store and its derived keys. Reopen to unlock again.
  public func close() { store = nil }

  private func unlocked() throws -> RecordStore {
    guard let store else { throw StoreError.closed }
    return store
  }

  public func read() throws -> DatabaseRevision { try unlocked().read() }

  @discardableResult public func transaction(
    expecting revision: UUID? = nil,
    _ change: @Sendable (inout DataSnapshot) throws -> Void
  ) throws -> DatabaseRevision {
    try unlocked().transaction(expecting: revision, change)
  }

  @discardableResult public func replace(with snapshot: DataSnapshot, expecting revision: UUID)
    throws -> DatabaseRevision
  {
    try unlocked().replace(with: snapshot, expecting: revision)
  }
}

extension EncryptedDatabase {
  public func revisionID() throws -> UUID {
    try unlocked().revisionID()
  }

  public func medicationLogs(profileId: UUID, from: LocalDate, through: LocalDate) throws
    -> [MedicationLog]
  {
    try unlocked().medicationLogs(profileId: profileId, from: from, through: through)
  }

  public func attachmentMetadata() throws -> [AttachmentMetadata] {
    try unlocked().attachmentMetadata()
  }

  public func attachment(id: UUID) throws -> Attachment? {
    try unlocked().attachment(id: id)
  }

  public func activeEstimationPreference(profileId: UUID, targetId: String) throws
    -> EstimationPreference?
  {
    try unlocked().activeEstimationPreference(profileId: profileId, targetId: targetId)
  }

  public func personalPkModel(seriesId: UUID, revision: Int32) throws -> PersonalPkModel? {
    try unlocked().personalPkModel(seriesId: seriesId, revision: revision)
  }

  public func labMarker(profileId: UUID?, code: String) throws -> LabMarker? {
    try unlocked().labMarker(profileId: profileId, code: code)
  }

  public func symptomDefinition(profileId: UUID, name: String) throws -> SymptomDefinition? {
    try unlocked().symptomDefinition(profileId: profileId, name: name)
  }

  public func medicationLog(profileId: UUID, sourceApp: String, externalId: String) throws
    -> MedicationLog?
  {
    try unlocked().medicationLog(profileId: profileId, sourceApp: sourceApp, externalId: externalId)
  }

  public func labReport(profileId: UUID, sourceApp: String, externalId: String) throws -> LabReport?
  {
    try unlocked().labReport(profileId: profileId, sourceApp: sourceApp, externalId: externalId)
  }

  public func updateMedicationLogNotes(id: UUID, notes: String?, expecting revision: UUID) throws
    -> UUID
  {
    try unlocked().updateMedicationLogNotes(id: id, notes: notes, expecting: revision)
  }
}
