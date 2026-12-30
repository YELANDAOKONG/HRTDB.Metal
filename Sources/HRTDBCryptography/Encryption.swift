internal import CHRTCrypto
import CryptoKit
import Foundation

public enum ProtectionError: Error {
  case invalidLength, authenticationFailed, invalidKey, keyConsumed, operationFailed
}
extension SymmetricKey {
  var bytes: [UInt8] { withUnsafeBytes { Array($0) } }
  static func randomBytes(_ count: Int) -> Data {
    SymmetricKey(size: .init(bitCount: count * 8)).withUnsafeBytes { Data($0) }
  }
}
public enum EntropyKeyDerivation {
  public static func deriveKey(
    _ input: SymmetricKey, outputLength: Int, salt: Data = Data(), info: Data = Data()
  ) throws -> SymmetricKey {
    guard (0...16320).contains(outputLength) else { throw ProtectionError.invalidLength }
    if outputLength == 0 { return SymmetricKey(data: Data()) }
    return HKDF<SHA512>.deriveKey(
      inputKeyMaterial: input, salt: salt, info: info, outputByteCount: outputLength)
  }
}
public enum PasswordKeyDerivation {
  /// Interoperability with existing Argon2id backups. Native exports use deriveKey.
  public static func importKey(
    _ password: Data, salt: Data, memoryKiB: Int, iterations: Int, lanes: Int
  ) throws -> SymmetricKey {
    guard (1...4).contains(lanes), (8 * lanes...262144).contains(memoryKiB),
      (1...10).contains(iterations), (8...255).contains(salt.count)
    else { throw ProtectionError.invalidLength }
    var buffer = [UInt8](repeating: 0, count: 32)
    defer { buffer.withUnsafeMutableBytes { _ = memset_s($0.baseAddress!, $0.count, 0, $0.count) } }
    guard hrt_argon_import(Array(password), password.count, Array(salt), salt.count, &buffer,
                           memoryKiB, iterations, lanes)
    else { throw ProtectionError.operationFailed }
    return SymmetricKey(data: buffer)
  }

  public static func generateSalt() -> Data { .init(SymmetricKey.randomBytes(16)) }
  public static func deriveKey(_ password: Data, salt: Data, outputLength: Int) throws
    -> SymmetricKey
  {
    guard salt.count >= 8, outputLength >= 4, outputLength <= Int(Int32.max) else {
      throw ProtectionError.invalidLength
    }
    var buffer = [UInt8](repeating: 0, count: outputLength)
    defer { buffer.withUnsafeMutableBytes { _ = memset_s($0.baseAddress!, $0.count, 0, $0.count) } }
    guard hrt_argon(Array(password), password.count, Array(salt), salt.count, &buffer, outputLength)
    else { throw ProtectionError.operationFailed }
    return SymmetricKey(data: buffer)
  }
}
private func transform(
  _ mode: Int32, _ encrypt: Bool, _ key: SymmetricKey, _ nonce: Data, _ data: Data,
  _ aad: Data = Data()
) throws -> Data {
  let count = data.count + (mode == 0 ? (encrypt ? 16 : -16) : 0)
  guard nonce.count == 16, key.bitCount == (mode == 0 ? 256 : 512), count >= 0 else {
    throw ProtectionError.invalidLength
  }
  var out = [UInt8](repeating: 0, count: count)
  let ok = key.withUnsafeBytes { bytes in
    hrt_cipher(
      mode, encrypt, bytes.bindMemory(to: UInt8.self).baseAddress, Array(nonce), Array(aad),
      aad.count, Array(data), data.count, &out, count)
  }
  guard ok else { throw ProtectionError.authenticationFailed }
  return Data(out)
}
private func halves(_ key: SymmetricKey, _ bits: Int) throws -> (SymmetricKey, SymmetricKey) {
  guard key.bitCount == bits else { throw ProtectionError.invalidLength }
  return key.withUnsafeBytes {
    (SymmetricKey(data: $0.prefix(bits / 16)), SymmetricKey(data: $0.suffix(bits / 16)))
  }
}
public enum LayeredEncryption {
  public static let keyLength = 64, overhead = 60
  public static func generateKey() -> SymmetricKey { .init(size: .init(bitCount: 512)) }
  public static func encrypt(
    _ plaintext: Data, key: SymmetricKey, authenticating aad: Data = Data()
  ) throws -> Data {
    let (outer, inner) = try halves(key, 512)
    let nonce = SymmetricKey.randomBytes(16)
    let payload = try nonce + transform(0, true, inner, nonce, plaintext, aad)
    guard let combined = try AES.GCM.seal(payload, using: outer, authenticating: aad).combined
    else { throw ProtectionError.operationFailed }
    return combined
  }
  public static func decrypt(
    _ ciphertext: Data, key: SymmetricKey, authenticating aad: Data = Data()
  ) throws -> Data {
    let (outer, inner) = try halves(key, 512)
    guard ciphertext.count >= overhead else { throw ProtectionError.invalidLength }
    do {
      let payload = try AES.GCM.open(.init(combined: ciphertext), using: outer, authenticating: aad)
      return try transform(0, false, inner, payload.prefix(16), payload.dropFirst(16), aad)
    } catch { throw ProtectionError.authenticationFailed }
  }
}
/// Length-preserving XTS data units. The caller must provide separate integrity protection.
public enum StorageEncryption {
  public static let keyLength = 128
  public static func generateKey() -> SymmetricKey { .init(size: .init(bitCount: 1024)) }
  public static func encrypt(_ data: Data, key: SymmetricKey, tweak: Data) throws -> Data {
    try run(data, key, tweak, true)
  }
  public static func decrypt(_ data: Data, key: SymmetricKey, tweak: Data) throws -> Data {
    try run(data, key, tweak, false)
  }
  private static func run(_ data: Data, _ key: SymmetricKey, _ tweak: Data, _ encrypt: Bool) throws
    -> Data
  {
    let (aes, twofish) = try halves(key, 1024)
    guard (16...16_777_216).contains(data.count), tweak.count == 16 else {
      throw ProtectionError.invalidLength
    }
    var middle = try transform(encrypt ? 2 : 1, encrypt, encrypt ? twofish : aes, tweak, data)
    defer { middle.resetBytes(in: 0..<middle.count) }
    return try transform(encrypt ? 1 : 2, encrypt, encrypt ? aes : twofish, tweak, middle)
  }
}
