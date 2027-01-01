import CryptoKit
import Foundation

/// Computes and verifies full-length HMAC-SHA-512 tags.
public enum MessageAuthentication {
  public static let tagLength = SHA512.byteCount

  public static func computeTag(_ message: Data, key: SymmetricKey) -> Data {
    Data(HMAC<SHA512>.authenticationCode(for: message, using: key))
  }

  /// Writes the tag into the first 64 bytes, leaving any remaining bytes unchanged.
  /// Throws `ProtectionError.invalidLength` if the output is too short.
  public static func computeTag(_ message: Data, key: SymmetricKey, output: inout Data) throws {
    guard output.count >= tagLength else { throw ProtectionError.invalidLength }
    let tag = computeTag(message, key: key)
    output.replaceSubrange(output.prefix(tagLength).indices, with: tag)
  }

  /// Rejects truncated or extended tags before verification.
  public static func verify(_ message: Data, key: SymmetricKey, tag: Data) -> Bool {
    guard tag.count == tagLength else { return false }
    return HMAC<SHA512>.isValidAuthenticationCode(tag, authenticating: message, using: key)
  }
}
