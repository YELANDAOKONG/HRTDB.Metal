import CryptoKit
import Foundation
import HRTDBCryptography
import HRTDBDomain

private struct EnvelopeVersion {
  let major, minor, patch, revision: Int32
  static let current = EnvelopeVersion(major: 0, minor: 0, patch: 0, revision: 0)

  var wire: Wire {
    .object([
      "Major": .integer(major), "Minor": .integer(minor),
      "Patch": .integer(patch), "Revision": .integer(revision),
    ])
  }

  var token: String { "\(major).\(minor).\(patch).\(revision)" }
}

public enum DataEncryptionCredentials: Sendable {
  case password(String)
  case key(SymmetricKey)
  var method: String {
    switch self {
    case .password: "Argon2id"
    case .key: "HkdfSha512"
    }
  }
  func derive(_ salt: Data) throws -> SymmetricKey {
    switch self {
    case .password(let password):
      return try PasswordKeyDerivation.deriveKey(Data(password.utf8), salt: salt, outputLength: 64)
    case .key(let key):
      guard key.bitCount >= 256 else { throw ProtectionError.invalidLength }
      return try EntropyKeyDerivation.deriveKey(
        key, outputLength: 64, salt: salt, info: Data("HRTDB DATA Encryption".utf8))
    }
  }
  func aad(_ format: DataFormat, _ salt: Data) -> Data {
    let name =
      switch format {
      case .json: "Json"
      case .yaml: "Yaml"
      case .bson: "Bson"
      }
    return Data("HRTDB DATA\n\(name)\n\(EnvelopeVersion.current.token)\n\(method)\n".utf8) + salt
  }
}
extension HrtDbData {
  public static func export(
    _ snapshot: DataSnapshot, format: DataFormat = .json, credentials c: DataEncryptionCredentials
  ) throws -> Data {
    var data = try export(snapshot, format: format)
    defer { data.resetBytes(in: 0..<data.count) }
    let salt = PasswordKeyDerivation.generateSalt()
    let payload = try LayeredEncryption.encrypt(
      data, key: c.derive(salt), authenticating: c.aad(format, salt))
    let envelope = Wire.object([
      "EnvelopeVersion": EnvelopeVersion.current.wire,
      "KeyDerivation": .string(c.method), "Salt": .bytes(salt), "Ciphertext": .bytes(payload),
    ])
    return try envelope.encoded(format)
  }
  private static func envelope(_ data: Data, _ format: DataFormat) throws -> (String, Data, Data) {
    var parser = WireParser(format == .yaml ? try YAML.flow(data) : data)
    guard case .object(let fields) = try parser.document(bson: format == .bson, root: "Envelope"),
      fields["EnvelopeVersion"]?.json == EnvelopeVersion.current.wire.json,
      case .string(let method) = fields["KeyDerivation"], case .bytes(let salt) = fields["Salt"],
      case .bytes(let payload) = fields["Ciphertext"], salt.count == 16, payload.count >= 60
    else { throw HRTError.invalidDocument }
    return (method, salt, payload)
  }
  public static func isEncrypted(_ data: Data, format: DataFormat = .json) throws -> Bool {
    if (try? envelope(data, format)) != nil { return true }
    _ = try decode(data, format: format)
    return false
  }
  public static func decode(
    _ data: Data, format: DataFormat = .json, credentials c: DataEncryptionCredentials
  ) throws -> DataSnapshot {
    let (method, salt, payload) = try envelope(data, format)
    guard method == c.method else { throw ProtectionError.invalidKey }
    var clear = try LayeredEncryption.decrypt(
      payload, key: c.derive(salt), authenticating: c.aad(format, salt))
    defer { clear.resetBytes(in: 0..<clear.count) }
    return try decode(clear, format: format)
  }
  public static func readVersion(
    _ data: Data, format: DataFormat = .json, credentials: DataEncryptionCredentials? = nil
  ) throws -> GeneralVersion {
    if let credentials {
      return try decode(data, format: format, credentials: credentials).generalVersion
    }
    return try decode(data, format: format).generalVersion
  }
}
extension HrtDbData {
  public static func read(from url: URL, credentials: DataEncryptionCredentials) throws
    -> DataSnapshot
  {
    try decode(Data(contentsOf: url), format: DataFormat(url: url), credentials: credentials)
  }
  public static func write(
    _ snapshot: DataSnapshot, to url: URL, credentials: DataEncryptionCredentials
  ) throws {
    try export(
      snapshot, format: DataFormat(url: url), credentials: credentials
    ).write(
      to: url, options: .atomic)
  }
}
