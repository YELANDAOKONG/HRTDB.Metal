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
    let bytes = try JSONEncoder().encode(parts.map { $0.precomposedStringWithCanonicalMapping })
    return try protection?.blindIndex(bytes, scope: scope) ?? Data(SHA256.hash(data: bytes))
  }

  func lookup(_ marker: LabMarker) throws -> Data {
    try index("marker", [marker.profileId?.uuidString ?? "", marker.code])
  }

  func lookup(_ definition: SymptomDefinition) throws -> Data {
    try index("symptom", [definition.profileId.uuidString, definition.name])
  }

  func lookup(_ log: MedicationLog) throws -> Data? {
    guard let source = log.sourceApp, let id = log.externalId else { return nil }
    return try index("medicationLog", [log.profileId.uuidString, source, id])
  }

  func lookup(_ report: LabReport) throws -> Data? {
    guard let source = report.sourceApp, let id = report.externalId else { return nil }
    return try index("labReport", [report.profileId.uuidString, source, id])
  }
}
