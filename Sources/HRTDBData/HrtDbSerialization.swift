import Foundation
import HRTDBDomain

/// The .NET reader requires the computed Residual field that the protocol draft omits.
public enum ExportCompatibility: Sendable { case dotNet, protocolDraft }

/// Serializes individual protocol objects. Use HrtDbData to validate relationships
/// and the supported version when importing or exporting a complete dataset.
public enum HrtDbSerialization {
  private static func root<T>(_ type: T.Type) throws -> String {
    let name = String(describing: type)
    guard name != "Envelope", Wire.schema[name] != nil else { throw HRTError.unsupportedFormat }
    return name
  }
  public static func encode<T: Encodable>(
    _ value: T, format: DataFormat = .json, compatibility: ExportCompatibility = .dotNet
  ) throws -> Data {
    let name = try root(T.self)
    var parser = WireParser(try JSONEncoder().encode(value))
    parser.emitResidual = compatibility == .dotNet
    return try parser.document(root: name).encoded(format)
  }
  public static func decode<T: Decodable>(
    _ type: T.Type, from data: Data, format: DataFormat = .json
  ) throws -> T {
    let name = try root(type)
    var parser = WireParser(format == .yaml ? try YAML.flow(data) : data)
    let value = try parser.document(bson: format == .bson, root: name)
    do { return try JSONDecoder().decode(type, from: Data(value.json.utf8)) } catch let e
      as HRTError
    { throw e } catch { throw HRTError.invalidDocument }
  }
}
extension Wire {
  func encoded(_ format: DataFormat) throws -> Data {
    switch format {
    case .json: return Data(json.utf8)
    case .yaml: return Data((yaml(0) + "\n").utf8)
    case .bson: return try bson()
    }
  }
  private func yaml(_ indent: Int) -> String {
    let pad = String(repeating: " ", count: indent)
    func line(_ key: String, _ item: Wire) -> String {
      switch item {
      case .object(let map) where !map.isEmpty: return pad + key + "\n" + item.yaml(indent + 2)
      case .array(let list) where !list.isEmpty: return pad + key + "\n" + item.yaml(indent + 2)
      default: return pad + key + " " + item.json
      }
    }
    switch self {
    case .object(let map):
      return map.keys.sorted().map { line($0 + ":", map[$0]!) }.joined(separator: "\n")
    case .array(let list): return list.map { line("-", $0) }.joined(separator: "\n")
    default: return pad + json
    }
  }
}
