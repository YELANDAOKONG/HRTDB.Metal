internal import CHRTCrypto
import CryptoKit
import Foundation

enum HybridDomain {
  static func prefix(_ suite: Data, _ domain: Data, _ publicKey: Data) throws -> Data {
    guard var length = Int32(exactly: domain.count)?.bigEndian else {
      throw ProtectionError.invalidLength
    }
    var bytes = suite
    bytes.append(0)
    withUnsafeBytes(of: &length) { bytes.append(contentsOf: $0) }
    bytes.append(domain)
    bytes.append(publicKey)
    return bytes
  }
}
private final class KeyHandle {
  let pointer: OpaquePointer
  let encoded: Data
  init(signing: Bool) throws {
    var buffer = [UInt8](repeating: 0, count: signing ? 2336 : 384)
    guard let pointer = hrt_generate(signing, &buffer) else {
      throw ProtectionError.operationFailed
    }
    self.pointer = pointer
    encoded = Data(buffer)
  }
  deinit { hrt_destroy(pointer) }
}
public enum HybridExchange {
  public static let publicKeyLength = 1665, encapsulationLength = 1569, sharedKeyLength = 64
  private static let suite = Data(
    "Beacon/Exchange/ECDHE-P384/FFDHE3072/ML-KEM-768/HKDF-SHA512".utf8)
  public struct PublicKey: Sendable {
    public let rawRepresentation: Data
    fileprivate let ec: P384.KeyAgreement.PublicKey, ml: MLKEM768.PublicKey
    fileprivate let dh: Data
    public init(rawRepresentation bytes: Data) throws {
      guard bytes.count == publicKeyLength else { throw ProtectionError.invalidLength }
      ec = try .init(x963Representation: bytes.prefix(97))
      dh = Data(bytes.dropFirst(97).prefix(384))
      guard hrt_valid_dh(Array(dh)) else { throw ProtectionError.invalidKey }
      ml = try .init(rawRepresentation: bytes.suffix(1184))
      rawRepresentation = bytes
    }
    public func encapsulate(domain: Data = Data()) throws -> (packet: Data, key: SymmetricKey) {
      let ephemeral = P384.KeyAgreement.PrivateKey()
      let handle = try KeyHandle(signing: false)
      let result = try ml.encapsulate()
      let packet = ephemeral.publicKey.x963Representation + handle.encoded + result.encapsulated
      let key = try derive(
        ephemeral, handle, ec, dh, result.sharedSecret, rawRepresentation, packet, domain)
      return (packet, key)
    }
  }
  public actor PrivateKey {
    public nonisolated let publicKey: PublicKey
    private var material: (P384.KeyAgreement.PrivateKey, KeyHandle, MLKEM768.PrivateKey)?
    public init() throws {
      let ec = P384.KeyAgreement.PrivateKey()
      let handle = try KeyHandle(signing: false)
      let ml = try MLKEM768.PrivateKey()
      publicKey = try PublicKey(
        rawRepresentation: ec.publicKey.x963Representation + handle.encoded
          + ml.publicKey.rawRepresentation)
      material = (ec, handle, ml)
    }
    public func decapsulate(_ packet: Data, domain: Data = Data()) throws -> SymmetricKey {
      guard packet.count == encapsulationLength else { throw ProtectionError.invalidLength }
      guard let (ec, handle, ml) = material else { throw ProtectionError.keyConsumed }
      material = nil
      let peer = try P384.KeyAgreement.PublicKey(x963Representation: packet.prefix(97))
      let secret = try ml.decapsulate(Data(packet.suffix(1088)))
      return try derive(
        ec, handle, peer, Data(packet.dropFirst(97).prefix(384)), secret,
        publicKey.rawRepresentation, packet, domain)
    }
  }
  private static func derive(
    _ ec: P384.KeyAgreement.PrivateKey, _ dh: KeyHandle, _ peer: P384.KeyAgreement.PublicKey,
    _ other: Data, _ ml: SymmetricKey, _ recipient: Data, _ packet: Data, _ domain: Data
  ) throws -> SymmetricKey {
    let ecdh = try ec.sharedSecretFromKeyAgreement(with: peer)
    var input = [UInt8](repeating: 0, count: 464)
    defer { input.withUnsafeMutableBytes { _ = memset_s($0.baseAddress!, $0.count, 0, $0.count) } }
    let ok = input.withUnsafeMutableBufferPointer {
      hrt_agree(dh.pointer, Array(other), $0.baseAddress! + 48)
    }
    guard ok else { throw ProtectionError.invalidKey }
    ecdh.withUnsafeBytes { input.replaceSubrange(0..<48, with: $0) }
    ml.withUnsafeBytes { input.replaceSubrange(432..<464, with: $0) }
    let prefix = try HybridDomain.prefix(suite, domain, recipient) + packet
    let material = SymmetricKey(data: input)
    let first = try EntropyKeyDerivation.deriveKey(
      material, outputLength: 32, info: prefix + Data("AES-256-GCM".utf8))
    let second = try EntropyKeyDerivation.deriveKey(
      material, outputLength: 32, info: prefix + Data("Twofish-256-EAX".utf8))
    return SymmetricKey(data: first.bytes + second.bytes)
  }
}
public enum HybridSignature {
  public static let publicKeyLength = 2433, signatureLength = 3789
  private static let suite = Data(
    "Beacon/Signature/ECDSA-P384/RSA-PSS-3072/HashML-DSA-65/SHA512".utf8)
  private static func components(_ bytes: Data, _ message: Data, _ domain: Data) throws -> (
    SHA512.Digest, [UInt8], [UInt8]
  ) {
    let prefix = try HybridDomain.prefix(suite, domain, bytes)
    func input(_ label: String) -> Data { prefix + Data(label.utf8) + Data([0]) + message }
    return (
      SHA512.hash(data: input("ECDSA")), Array(input("RSA-PSS")),
      Array(SHA512.hash(data: input("HashML-DSA")))
    )
  }
  public struct PublicKey: Sendable {
    public let rawRepresentation: Data
    private let ec: P384.Signing.PublicKey
    public init(rawRepresentation bytes: Data) throws {
      guard bytes.count == publicKeyLength else { throw ProtectionError.invalidLength }
      ec = try .init(x963Representation: bytes.prefix(97))
      guard hrt_valid_signer(Array(bytes.dropFirst(97))) else { throw ProtectionError.invalidKey }
      rawRepresentation = bytes
    }
    public func isValidSignature(_ signature: Data, for message: Data, domain: Data = Data())
      -> Bool
    {
      guard signature.count == signatureLength,
        let sig = try? P384.Signing.ECDSASignature(rawRepresentation: signature.prefix(96)),
        let (hash, rsa, ml) = try? components(rawRepresentation, message, domain),
        ec.isValidSignature(sig, for: hash)
      else { return false }
      return hrt_verify(
        Array(rawRepresentation.dropFirst(97)), rsa, rsa.count, ml, Array(signature.dropFirst(96)))
    }
  }
  public actor PrivateKey {
    public nonisolated let publicKey: PublicKey
    private let handle: KeyHandle, ec: P384.Signing.PrivateKey
    public init() throws {
      let ec = P384.Signing.PrivateKey()
      let handle = try KeyHandle(signing: true)
      self.handle = handle
      self.ec = ec
      publicKey = try PublicKey(rawRepresentation: ec.publicKey.x963Representation + handle.encoded)
    }
    public func signature(for message: Data, domain: Data = Data()) throws -> Data {
      let (hash, rsa, ml) = try components(publicKey.rawRepresentation, message, domain)
      var bytes = [UInt8](repeating: 0, count: 3693)
      guard hrt_sign(handle.pointer, rsa, rsa.count, ml, &bytes) else {
        throw ProtectionError.operationFailed
      }
      return try ec.signature(for: hash).rawRepresentation + Data(bytes)
    }
  }
}
