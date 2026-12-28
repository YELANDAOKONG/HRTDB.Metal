import CryptoKit
import Foundation
import Testing

@testable import HRTDBCryptography

private let vector = Data(0..<128)
private let message = Data("message".utf8)
private let domain = Data("test-domain".utf8)
private func hex(_ data: Data) -> String { data.map { String(format: "%02X", $0) }.joined() }
private var folder: URL? {
  ProcessInfo.processInfo.environment["HRTDB_TEST_OUTPUT"].map { URL(filePath: $0) }
}

struct StorageEncryptionTests {
  @Test(arguments: [16, 17, 31, 32, 37, 47, 64, 4096]) func lengths(_ count: Int) throws {
    let bytes = Data(repeating: 127, count: count)
    let key = StorageEncryption.generateKey()
    let tweak = vector.prefix(16)
    let encrypted = try StorageEncryption.encrypt(bytes, key: key, tweak: tweak)
    #expect(encrypted.count == count)
    #expect(encrypted != bytes)
    #expect(try StorageEncryption.decrypt(encrypted, key: key, tweak: tweak) == bytes)
    #expect(try StorageEncryption.encrypt(bytes, key: key, tweak: vector.suffix(16)) != encrypted)
  }
  @Test func dotNet() throws {
    let result = try StorageEncryption.encrypt(
      vector.prefix(37), key: SymmetricKey(data: vector), tweak: vector.prefix(16))
    #expect(
      hex(result) == "7057DC70E8A454EF09C88A7FA012F3FDED34F687ABDA5170C06707EFEEB663153A82A1BCA8")
  }
  @Test func invalid() {
    let key = StorageEncryption.generateKey()
    #expect(throws: ProtectionError.invalidLength) {
      try StorageEncryption.encrypt(Data(), key: key, tweak: vector.prefix(16))
    }
    #expect(throws: ProtectionError.invalidLength) {
      try StorageEncryption.encrypt(vector, key: key, tweak: Data())
    }
    #expect(throws: ProtectionError.invalidLength) {
      try StorageEncryption.encrypt(vector, key: .init(size: .bits256), tweak: vector.prefix(16))
    }
  }
}
struct PasswordKeyDerivationTests {
  @Test func dotNet() throws {
    let result = try PasswordKeyDerivation.deriveKey(
      vector.prefix(37), salt: vector.prefix(16), outputLength: 64)
    #expect(
      hex(Data(result.bytes))
        == "FE4C08B0342A8C8941DAFA90AD2AA0C7DB0327E118BE258F6FBEB0786386A1E738A0C76481C9B0FBF5A16024E56260C937E43BEED64B77F80B6A542B33763A03"
    )
  }
  @Test func invalid() {
    #expect(throws: ProtectionError.invalidLength) {
      try PasswordKeyDerivation.deriveKey(vector, salt: Data(), outputLength: 64)
    }
    #expect(throws: ProtectionError.invalidLength) {
      try PasswordKeyDerivation.deriveKey(vector, salt: vector, outputLength: 3)
    }
  }
  @Test func salt() {
    #expect(PasswordKeyDerivation.generateSalt().count == 16)
    #expect(PasswordKeyDerivation.generateSalt() != PasswordKeyDerivation.generateSalt())
  }
}
struct EntropyKeyDerivationTests {
  @Test(arguments: [0, 32, 80, 16320]) func sizes(_ count: Int) throws {
    let key = SymmetricKey(data: vector)
    let result = try EntropyKeyDerivation.deriveKey(key, outputLength: count)
    #expect(result.bitCount == count * 8)
    if count > 0 {
      #expect(result == HKDF<SHA512>.deriveKey(inputKeyMaterial: key, outputByteCount: count))
    }
  }
  @Test(arguments: [-1, 16321]) func invalid(_ n: Int) {
    #expect(throws: ProtectionError.invalidLength) {
      try EntropyKeyDerivation.deriveKey(.init(size: .bits256), outputLength: n)
    }
  }
}
struct LayeredEncryptionTests {
  @Test(arguments: [Data(), vector]) func authenticated(_ data: Data) throws {
    let key = LayeredEncryption.generateKey()
    var sealed = try LayeredEncryption.encrypt(data, key: key, authenticating: domain)
    #expect(sealed.count == data.count + 60)
    #expect(try LayeredEncryption.decrypt(sealed, key: key, authenticating: domain) == data)
    #expect(throws: ProtectionError.authenticationFailed) {
      try LayeredEncryption.decrypt(sealed, key: key)
    }
    sealed[13] ^= 1
    #expect(throws: ProtectionError.authenticationFailed) {
      try LayeredEncryption.decrypt(sealed, key: key, authenticating: domain)
    }
  }

}
struct HybridDomainTests {
  @Test func prefix() throws {
    #expect(
      try HybridDomain.prefix(Data([1, 2]), Data([3, 4, 5]), Data([6, 7]))
        == Data([1, 2, 0, 0, 0, 0, 3, 3, 4, 5, 6, 7]))
  }
}
struct HybridExchangeTests {
  @Test func agreement() async throws {
    let recipient = try HybridExchange.PrivateKey()
    let imported = try HybridExchange.PublicKey(
      rawRepresentation: recipient.publicKey.rawRepresentation)
    let (packet, key) = try imported.encapsulate(domain: domain)
    #expect(try await recipient.decapsulate(packet, domain: domain) == key)
    await #expect(throws: ProtectionError.keyConsumed) { try await recipient.decapsulate(packet) }
  }
  @Test func invalid() async throws {
    #expect(throws: (any Error).self) {
      try HybridExchange.PublicKey(rawRepresentation: Data(repeating: 0, count: 1665))
    }
    let recipient = try HybridExchange.PrivateKey()
    await #expect(throws: ProtectionError.invalidLength) { try await recipient.decapsulate(Data()) }
    let (packet, key) = try recipient.publicKey.encapsulate()
    #expect(try await recipient.decapsulate(packet, domain: domain) != key)
  }
}
struct HybridSignatureTests {
  @Test func verify() async throws {
    let signer = try HybridSignature.PrivateKey()
    let pk = try HybridSignature.PublicKey(rawRepresentation: signer.publicKey.rawRepresentation)
    let signature = try await signer.signature(for: message, domain: domain)
    #expect(pk.isValidSignature(signature, for: message, domain: domain))
    #expect(!pk.isValidSignature(signature, for: message))
    #expect(!pk.isValidSignature(signature, for: vector, domain: domain))
    for i in [0, 96, 480, 3788] {
      var bad = signature
      bad[i] ^= 1
      #expect(!pk.isValidSignature(bad, for: message, domain: domain))
    }
    if let folder {
      try pk.rawRepresentation.write(to: folder.appending(path: "sign.pub"))
      try signature.write(to: folder.appending(path: "sign.sig"))
    }
  }
}

@Test func verifyDotNetSignature() throws {
  let key = try HybridSignature.PublicKey(
    rawRepresentation: Data(
      contentsOf: #require(Bundle.module.url(forResource: "net", withExtension: "pub"))))
  let signature = try Data(
    contentsOf: #require(Bundle.module.url(forResource: "net", withExtension: "sig")))
  #expect(key.isValidSignature(signature, for: message, domain: domain))
}
