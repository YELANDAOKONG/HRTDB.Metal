import CryptoKit
import Foundation
import HRTDBCryptography
import HRTDBData
import HRTDBDomain
@testable import HRTDBEntities
@testable import HRTDBEntitiesEncryption
import SwiftData
import Testing

struct EncryptedDatabaseTests {
  private func withFile(_ body: (URL) async throws -> Void) async throws {
    let dir = URL.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try await body(dir.appending(path: "records.store"))
  }

  @Test func keyLifecycleAndRevisions() async throws {
    try await withFile { url in
      let key = SymmetricKey(size: .bits256)
      let db = try await EncryptedDatabase.open(url: url, credentials: .key(key))
      let initial = try await db.read()
      let saved = try await db.transaction(expecting: initial.id) {
        $0.profiles.append(Profile(displayName: "Private name"))
      }
      await #expect(throws: HRTError.conflict) {
        try await db.replace(with: initial.snapshot, expecting: initial.id)
      }
      await db.close()
      await #expect(throws: EncryptedDatabase.StoreError.closed) { try await db.read() }
      await #expect(throws: ProtectionError.authenticationFailed) {
        try await EncryptedDatabase.open(url: url, credentials: .key(.init(size: .bits256)))
      }
      let reopened = try await EncryptedDatabase.open(url: url, credentials: .key(key))
      let loaded = try await reopened.read()
      #expect(loaded.id == saved.id)
      #expect(loaded.snapshot == saved.snapshot)
      let replaced = try await reopened.replace(with: initial.snapshot, expecting: saved.id)
      #expect(replaced.snapshot == initial.snapshot)
    }
  }

  @Test func passwordProtectsEmptyStore() async throws {
    try await withFile { url in
      let password = String(repeating: "a", count: 32)
      let db = try await EncryptedDatabase.open(url: url, credentials: .password(password))
      let initial = try await db.read()
      await db.close()
      await #expect(throws: EncryptedDatabase.StoreError.incompatibleStore) {
        try await EncryptedDatabase.open(url: url, credentials: .key(.init(data: Data(password.utf8))))
      }
      await #expect(throws: ProtectionError.authenticationFailed) {
        try await EncryptedDatabase.open(url: url, credentials: .password("wrong"))
      }
      let reopened = try await EncryptedDatabase.open(url: url, credentials: .password(password))
      #expect(try await reopened.read().id == initial.id)
    }
  }

  @Test func rejectsInvalidInputsAndPlaintextStore() async throws {
    try await withFile { url in
      for credential in [DataEncryptionCredentials.password(""), .key(.init(size: .bits128))] {
        await #expect(throws: ProtectionError.invalidLength) {
          try await EncryptedDatabase.open(url: url, credentials: credential)
        }
        #expect(!FileManager.default.fileExists(atPath: url.path))
      }
      let plain = try HrtDbContext(plaintextURL: url)
      let saved = try await plain.transaction { $0.profiles.append(Profile(displayName: "Old")) }
      await #expect(throws: EncryptedDatabase.StoreError.incompatibleStore) {
        try await EncryptedDatabase.open(url: url, credentials: .key(.init(size: .bits256)))
      }
      #expect(try await plain.read().snapshot == saved.snapshot)
    }
  }

  @Test func tamperedStoreFailsAtOpen() async throws {
    try await withFile { url in
      let key = SymmetricKey(size: .bits256)
      let db = try await EncryptedDatabase.open(url: url, credentials: .key(key))
      try await db.transaction { $0.profiles.append(Profile(displayName: "Private name")) }
      await db.close()
      let container = try ModelContainer(
        for: StoredRecord.self, configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
      let context = ModelContext(container)
      let rows = try context.fetch(FetchDescriptor<StoredRecord>())
      let row = try #require(rows.first { $0.address.hasPrefix("Profile:") })
      #expect(row.payload.range(of: Data("Private name".utf8)) == nil)
      var bytes = row.payload
      bytes[0] ^= 1
      row.payload = bytes
      try context.save()
      await #expect(throws: ProtectionError.authenticationFailed) {
        try await EncryptedDatabase.open(url: url, credentials: .key(key))
      }
    }
  }

  @Test func authenticatesUnitsAndIdentity() throws {
    let key = SymmetricKey(size: .bits256)
    let cipher = try StoreCipher(.key(key), manifest: nil)
    let other = try StoreCipher(.key(key), manifest: nil)
    for length in [0, 1, 15, 16, 17, 1048575, 1048576, 1048577] {
      let data = Data(repeating: 42, count: length)
      let sealed = try cipher.transform(data, address: "A", seal: true)
      #expect(try cipher.transform(sealed, address: "A", seal: false) == data)
      #expect(throws: ProtectionError.authenticationFailed) {
        try cipher.transform(sealed, address: "B", seal: false)
      }
      #expect(throws: ProtectionError.authenticationFailed) {
        try other.transform(sealed, address: "A", seal: false)
      }
      #expect(throws: ProtectionError.authenticationFailed) {
        try cipher.transform(sealed.dropLast(), address: "A", seal: false)
      }
    }
  }
}
