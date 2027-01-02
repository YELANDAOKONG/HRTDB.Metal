import CryptoKit
import Foundation
import HRTDBDomain

package protocol RecordProtection: Sendable {
  var header: Data { get }
  func transform(_ data: Data, address: String, seal: Bool) throws -> Data
  func blindIndex(_ data: Data, scope: String) throws -> Data
}

func required<T>(_ value: T?) throws -> T {
  guard let value else { throw HRTError.invalidDocument }
  return value
}

struct FieldCodec {
  let protection: (any RecordProtection)?
  let address: String

  func child(_ name: String, _ position: Int) -> Self {
    Self(protection: protection, address: "\(address)/\(name)/\(position)")
  }

  func seal(_ data: Data, _ field: String) throws -> Data {
    try protection?.transform(data, address: address + "/" + field, seal: true) ?? data
  }

  func open(_ data: Data, _ field: String) throws -> Data {
    try protection?.transform(data, address: address + "/" + field, seal: false) ?? data
  }

  func encode<T: Encodable>(_ value: T, _ field: String) throws -> Data {
    try seal(JSONEncoder().encode(value), field)
  }

  func decode<T: Decodable>(_ data: Data, _ field: String) throws -> T {
    try JSONDecoder().decode(T.self, from: open(data, field))
  }

  func index(_ scope: String, _ parts: [String]) throws -> Data {
    let values = parts.map { $0.precomposedStringWithCanonicalMapping }
    if let protection {
      return try protection.blindIndex(JSONEncoder().encode(values), scope: scope)
    }
    // Plaintext stores share one token namespace across all record types.
    return Data(SHA256.hash(data: try JSONEncoder().encode([scope] + values)))
  }

  func markerIndex(_ profile: UUID?, _ code: String) throws -> Data {
    try index("marker", [profile?.uuidString ?? "", code])
  }

  func symptomIndex(_ profile: UUID, _ name: String) throws -> Data {
    try index("symptom", [profile.uuidString, name])
  }

  enum ExternalRecord: String { case medicationLog, labReport }

  func externalIndex(_ kind: ExternalRecord, _ profile: UUID, _ app: String, _ id: String) throws
    -> Data
  {
    try index(kind.rawValue, [profile.uuidString, app, id])
  }
}
