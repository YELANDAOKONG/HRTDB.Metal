import CryptoKit
import Foundation
import HRTDBCryptography
import HRTDBData
import HRTDBEntities

struct StoreCipher: RecordProtection {
  // Only the manifest carries this public prefix: format, version, KDF and salt.
  let header: Data
  private let storage: SymmetricKey
  private let authentication: SymmetricKey
  private static let unit = 1 << 20

  init(_ credentials: DataEncryptionCredentials, manifest: Data?) throws {
    var prefix = Data("HRTDB.SwiftData".utf8)
    prefix.append(2)
    switch credentials {
    case .password: prefix.append(1)
    case .key: prefix.append(2)
    }
    let salt: Data
    if let manifest {
      guard manifest.starts(with: prefix), manifest.count >= prefix.count + 16 else {
        throw EncryptedDatabase.StoreError.incompatibleStore
      }
      salt = Data(manifest.dropFirst(prefix.count).prefix(16))
    } else {
      salt = PasswordKeyDerivation.generateSalt()
    }
    header = prefix + salt
    let root: SymmetricKey
    switch credentials {
    case .password(let password):
      var bytes = Data(password.utf8)
      defer { bytes.resetBytes(in: bytes.indices) }
      root = try PasswordKeyDerivation.deriveKey(bytes, salt: salt, outputLength: 64)
    case .key(let key):
      root = try EntropyKeyDerivation.deriveKey(
        key, outputLength: 64, salt: salt, info: Data("HRTDB SwiftData root".utf8))
    }
    storage = try EntropyKeyDerivation.deriveKey(
      root, outputLength: StorageEncryption.keyLength, info: Data("HRTDB SwiftData XTS".utf8))
    authentication = try EntropyKeyDerivation.deriveKey(
      root, outputLength: 64, info: Data("HRTDB SwiftData MAC".utf8))
  }

  func blindIndex(_ data: Data, scope: String) throws -> Data {
    let key = try EntropyKeyDerivation.deriveKey(
      authentication, outputLength: 64, salt: header, info: Data("index/\(scope)".utf8))
    return MessageAuthentication.computeTag(data, key: key)
  }

  func transform(_ data: Data, address: String, seal: Bool) throws -> Data {
    let key = try EntropyKeyDerivation.deriveKey(
      authentication, outputLength: 64, salt: header, info: Data(address.utf8))
    if seal {
      // PKCS#7 ensures even the last unit contains a complete XTS block.
      var padded = data
      let padding = 16 - data.count % 16
      padded.append(Data(repeating: UInt8(padding), count: padding))
      defer { padded.resetBytes(in: padded.indices) }
      var result = Data()
      for offset in stride(from: 0, to: padded.count, by: Self.unit) {
        let tweak = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let block = padded.dropFirst(offset).prefix(Self.unit)
        result.append(tweak)
        result.append(try StorageEncryption.encrypt(Data(block), key: storage, tweak: tweak))
      }
      result.append(MessageAuthentication.computeTag(result, key: key))
      return result
    }

    // Authenticate all ordered tweak/ciphertext pairs before decrypting any unit.
    let size = MessageAuthentication.tagLength
    var body = data.dropLast(size)
    guard body.count >= 32, body.count.isMultiple(of: 16),
      MessageAuthentication.verify(body, key: key, tag: data.suffix(size))
    else { throw ProtectionError.authenticationFailed }
    var plaintext = Data()
    while !body.isEmpty {
      let tweak = Data(body.prefix(16))
      let block = body.dropFirst(16).prefix(Self.unit)
      plaintext.append(try StorageEncryption.decrypt(Data(block), key: storage, tweak: tweak))
      body = body.dropFirst(16 + block.count)
    }
    guard let last = plaintext.last, (1...16).contains(last),
      plaintext.suffix(Int(last)).allSatisfy({ $0 == last })
    else { throw ProtectionError.authenticationFailed }
    plaintext.removeLast(Int(last))
    return plaintext
  }
}
