import CryptoKit
import Foundation
import HRTDBCryptography
import HRTDBData
import HRTDBDomain
import SwiftData
import Testing

@testable import HRTDBEntities
@testable import HRTDBEntitiesEncryption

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
        try await EncryptedDatabase.open(
          url: url, credentials: .key(.init(data: Data(password.utf8))))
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
        for: Schema(StoreSchema.types),
        configurations: [ModelConfiguration(url: url, cloudKitDatabase: .none)])
      let context = ModelContext(container)
      let rows = try context.fetch(FetchDescriptor<ProfileRow>())
      let row = try #require(rows.first)
      #expect(row.valueDisplayName.range(of: Data("Private name".utf8)) == nil)
      var bytes = row.valueDisplayName
      bytes[0] ^= 1
      row.valueDisplayName = bytes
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
    for length in [0, 1, 15, 16, 17, 1_048_575, 1_048_576, 1_048_577] {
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

extension EncryptedDatabaseTests {
  @Test func authenticatesAttachmentWhenRequested() async throws {
    try await withFile { url in
      let credentials = DataEncryptionCredentials.key(.init(size: .bits256))
      let db = try await EncryptedDatabase.open(url: url, credentials: credentials)
      let saved = try await db.transaction {
        let profile = Profile()
        let journal = JournalRecord(profileId: profile.id, date: try LocalDate("2025-01-01"))
        $0.profiles = [profile]
        $0.journalRecords = [journal]
        $0.attachments = [
          Attachment(
            journalRecordId: journal.id, fileName: "note", contentType: "text/plain",
            content: Data("Private".utf8))
        ]
      }
      await db.close()
      let container = try ModelContainer(
        for: Schema(StoreSchema.types),
        configurations: [ModelConfiguration(url: url, cloudKitDatabase: .none)])
      let context = ModelContext(container)
      let bodies = try context.fetch(FetchDescriptor<AttachmentBody>())
      let body = try #require(bodies.first)
      var bytes = body.bytes
      bytes[0] ^= 1
      body.bytes = bytes
      try context.save()
      let reopened = try await EncryptedDatabase.open(url: url, credentials: credentials)
      #expect(try await reopened.attachmentMetadata().first?.fileName == "note")
      await #expect(throws: ProtectionError.authenticationFailed) {
        try await reopened.attachment(id: saved.snapshot.attachments[0].id)
      }
    }
  }

  @Test func authenticatesFieldAndOwner() async throws {
    try await withFile { url in
      let credentials = DataEncryptionCredentials.key(.init(size: .bits256))
      let db = try await EncryptedDatabase.open(url: url, credentials: credentials)
      try await db.transaction {
        $0.profiles = [Profile(displayName: "One", notes: "A"), Profile(displayName: "Two")]
      }
      await db.close()
      let container = try ModelContainer(
        for: Schema(StoreSchema.types),
        configurations: [ModelConfiguration(url: url, cloudKitDatabase: .none)])
      let context = ModelContext(container)
      let rows = try context.fetch(FetchDescriptor<ProfileRow>())
      #expect(rows.count == 2)
      let original = rows[0].valueDisplayName
      for replacement in [rows[0].valueNotes, rows[1].valueDisplayName] {
        rows[0].valueDisplayName = replacement
        try context.save()
        await #expect(throws: ProtectionError.authenticationFailed) {
          try await EncryptedDatabase.open(url: url, credentials: credentials)
        }
      }
      rows[0].valueDisplayName = original
      try context.save()
      let reopened = try await EncryptedDatabase.open(url: url, credentials: credentials)
      #expect(try await reopened.read().snapshot.profiles.count == 2)
    }
  }
}

extension EncryptedDatabaseTests {
  @Test func blindIndexOwnershipAndSwaps() async throws {
    try await withFile { url in
      let key = SymmetricKey(size: .bits256)
      let db = try await EncryptedDatabase.open(url: url, credentials: .key(key))
      let a = Profile(displayName: "A")
      let b = Profile(displayName: "B")
      let first = SymptomDefinition(profileId: a.id, name: "Café")
      let second = SymptomDefinition(profileId: a.id, name: "Other")
      let other = SymptomDefinition(profileId: b.id, name: first.name)
      let initial = try await db.transaction {
        $0.profiles = [a, b]
        $0.symptomDefinitions = [first, second, other]
      }
      await #expect(throws: HRTError.invalidDocument) {
        try await db.transaction { $0.symptomDefinitions[1].name = "Cafe\u{301}" }
      }
      let swapped = try await db.transaction(expecting: initial.id) {
        $0.symptomDefinitions[0].name = second.name
        $0.symptomDefinitions[1].name = first.name
      }
      await db.close()
      let reopened = try await EncryptedDatabase.open(url: url, credentials: .key(key))
      #expect(
        try await reopened.symptomDefinition(profileId: a.id, name: "Cafe\u{301}")?.id == second.id)
      #expect(
        try await reopened.symptomDefinition(profileId: b.id, name: first.name)?.id == other.id)
      try await reopened.transaction(expecting: swapped.id) { $0.symptomDefinitions.remove(at: 1) }
      #expect(try await reopened.symptomDefinition(profileId: a.id, name: first.name) == nil)
      try await reopened.transaction { $0.symptomDefinitions[0].name = first.name }
      #expect(
        try await reopened.symptomDefinition(profileId: a.id, name: first.name)?.id == first.id)
      await reopened.close()
    }
  }

  @Test func rejectsReassignedBlindIndex() async throws {
    try await withFile { url in
      let key = SymmetricKey(size: .bits256)
      let db = try await EncryptedDatabase.open(url: url, credentials: .key(key))
      let owner = Profile()
      try await db.transaction {
        $0.profiles = [owner]
        $0.symptomDefinitions = [.init(profileId: owner.id, name: "Private symptom")]
      }
      await db.close()
      let container = try ModelContainer(
        for: Schema(StoreSchema.types),
        configurations: [ModelConfiguration(url: url, cloudKitDatabase: .none)])
      let context = ModelContext(container)
      let row = try #require(context.fetch(FetchDescriptor<UniqueLookup>()).first)
      #expect(row.token.count == MessageAuthentication.tagLength)
      row.root = UUID()
      try context.save()
      await #expect(throws: HRTError.invalidDocument) {
        try await EncryptedDatabase.open(url: url, credentials: .key(key))
      }
    }
  }

  @Test func databaseEnforcesTokenUniqueness() throws {
    let container = try ModelContainer(
      for: UniqueLookup.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let token = Data(repeating: 42, count: MessageAuthentication.tagLength)
    for _ in 0..<2 {
      let context = ModelContext(container)
      context.insert(UniqueLookup(token: token, root: UUID()))
      try context.save()
    }
    // SwiftData upserts on a unique attribute. Two physical rows must never survive.
    #expect(try ModelContext(container).fetchCount(FetchDescriptor<UniqueLookup>()) == 1)
  }

  @Test func externalIndexScopesAndTupleBoundaries() throws {
    let key = SymmetricKey(size: .bits256)
    let owner = UUID()
    func fresh() throws -> FieldCodec {
      try FieldCodec(protection: StoreCipher(.key(key), manifest: nil), address: "")
    }
    let codec = try fresh()
    let token = try codec.externalIndex(.labReport, owner, "a/b", "c")
    #expect(try codec.externalIndex(.labReport, owner, "a", "b/c") != token)
    #expect(try codec.externalIndex(.medicationLog, owner, "a/b", "c") != token)
    #expect(try fresh().externalIndex(.labReport, owner, "a/b", "c") != token)
  }
}
