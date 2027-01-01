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

  /// Creates a new store or authenticates the existing manifest and records.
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
