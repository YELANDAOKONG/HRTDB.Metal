import Foundation
import HRTDBDomain

public enum DataFormat: Sendable, CaseIterable {
  case json, yaml, bson
  public init(url: URL) throws {
    switch url.pathExtension.lowercased() {
    case "json": self = .json
    case "yaml", "yml": self = .yaml
    case "bson": self = .bson
    default: throw HRTError.unsupportedFormat
    }
  }
}
public enum HrtDbData {
  public static func export(
    _ snapshot: DataSnapshot, format: DataFormat = .json
  ) throws -> Data {
    try snapshot.validate()
    return try HrtDbSerialization.encode(snapshot, format: format)
  }
  public static func decode(_ data: Data, format: DataFormat = .json) throws -> DataSnapshot {
    let snapshot = try HrtDbSerialization.decode(DataSnapshot.self, from: data, format: format)
    try snapshot.validate()
    return snapshot
  }
  public static func read(from url: URL) throws -> DataSnapshot {
    try decode(Data(contentsOf: url), format: DataFormat(url: url))
  }
  public static func write(
    _ snapshot: DataSnapshot, to url: URL
  ) throws {
    try export(snapshot, format: DataFormat(url: url)).write(
      to: url, options: .atomic)
  }
}
