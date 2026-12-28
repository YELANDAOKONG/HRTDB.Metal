import CryptoKit
import Foundation

/// SEC 1 uncompressed public-point encoding. Import through the corresponding
/// CryptoKit public-key type also validates that the point lies on the curve.
public enum NamedCurve: Int, Sendable, CaseIterable {
  case p256 = 32
  case p384 = 48
  case p521 = 66
  public var publicKeySize: Int { 1 + 2 * rawValue }
  public func encode(x: Data, y: Data) throws -> Data {
    guard x.count == rawValue, y.count == rawValue else { throw ProtectionError.invalidLength }
    if self == .p521, (x.first ?? 2) > 1 || (y.first ?? 2) > 1 { throw ProtectionError.invalidKey }
    return Data([4]) + x + y
  }
  public func decode(_ bytes: Data) throws -> (x: Data, y: Data) {
    guard bytes.count == publicKeySize, bytes.first == 4 else { throw ProtectionError.invalidKey }
    let x = Data(bytes.dropFirst().prefix(rawValue))
    let y = Data(bytes.suffix(rawValue))
    _ = try encode(x: x, y: y)
    return (x, y)
  }
  public func validate(_ bytes: Data) throws {
    _ = try decode(bytes)
    switch self {
    case .p256: _ = try P256.Signing.PublicKey(x963Representation: bytes)
    case .p384: _ = try P384.Signing.PublicKey(x963Representation: bytes)
    case .p521: _ = try P521.Signing.PublicKey(x963Representation: bytes)
    }
  }
}
