import Foundation
import HRTDBDomain

// Retain number tokens until the destination field type is known.
enum Wire {
  case object([String: Wire])
  case array([Wire])
  case string(String)
  case bytes(Data)
  case decimal(String)
  case integer(Int32)
  case real(Double)
  case boolean(Bool)
  case null
  static let schema: [String: [String: String]] = resource("Schema", bundle: .module)
  var json: String {
    switch self {
    case .object(let o):
      return "{" + o.keys.sorted().map { "\"" + $0 + "\":" + o[$0]!.json }.joined(separator: ",")
        + "}"
    case .array(let a): return "[" + a.map(\.json).joined(separator: ",") + "]"
    case .string(let s): return String(decoding: try! JSONEncoder().encode(s), as: UTF8.self)
    case .bytes(let b): return "\"" + b.base64EncodedString() + "\""
    case .decimal(let n): return n
    case .integer(let n): return String(n)
    case .real(let n): return String(n)
    case .boolean(let b): return String(b)
    case .null: return "null"
    }
  }
  static func numeric(_ s: String, _ type: String) throws -> Self {
    guard let m = s.wholeMatch(of: /-?(0|[1-9][0-9]*)(?:\.([0-9]+))?(?:[Ee]([+-]?[0-9]+))?/) else {
      throw HRTError.invalidDocument
    }
    switch type {
    case "Int32": if let i = Int32(s) { return .integer(i) }
    case "Double": if let d = Double(s), d.isFinite { return .real(d) }
    case "Decimal":
      guard let exponent = Int(m.3 ?? "0"), (-1000...1000).contains(exponent) else {
        throw HRTError.invalidDocument
      }
      let fraction = String(m.2 ?? "")
      var digits = String((String(m.1) + fraction).drop(while: { $0 == "0" }))
      if digits.isEmpty { return .decimal("0") }
      var scale = fraction.count - exponent
      while scale > 0, digits.last == "0" {
        digits.removeLast()
        scale -= 1
      }
      guard scale <= 28, digits.count + max(0, -scale) <= 29 else { throw HRTError.invalidDocument }
      digits += String(repeating: "0", count: max(0, -scale))
      guard digits.count < 29 || digits <= "79228162514264337593543950335" else {
        throw HRTError.invalidDocument
      }
      if scale > 0 {
        digits = String(repeating: "0", count: max(0, scale + 1 - digits.count)) + digits
        digits.insert(".", at: digits.index(digits.endIndex, offsetBy: -scale))
      }
      return .decimal((s.hasPrefix("-") ? "-" : "") + digits)
    default: break
    }
    throw HRTError.invalidDocument
  }
  static func text(_ s: String, _ type: String, bson: Bool) throws -> Self {
    switch type {
    case "Uuid":
      guard let id = UUID(uuidString: s), id.uuidString.lowercased() == s.lowercased() else {
        throw HRTError.invalidDocument
      }
      return .string(id.uuidString.lowercased())
    case "Bytes":
      guard !bson, let bytes = Data(base64Encoded: s), bytes.base64EncodedString() == s else {
        throw HRTError.invalidDocument
      }
      return .bytes(bytes)
    case "DateTimeOffset":
      let t = try Instant(s)
      guard !bson || t.description == s else { throw HRTError.invalidTime }
      return .string(t.description)
    case "Decimal" where bson: return try numeric(s, type)
    case "Int32", "Double", "Boolean", "Decimal": throw HRTError.invalidDocument
    default: return .string(s)
    }
  }
}
struct WireParser {
  let bytes: [UInt8]
  var i = 0
  var emitResidual = false
  // Newtonsoft includes the read-only Residual property in its contract.
  // The draft omits it. Always derive it from observed and predicted values.
  func object(_ fields: [String: Wire], type: String) throws -> Wire {
    guard type == "PkObservation", emitResidual || fields["Residual"] != nil else {
      return .object(fields)
    }
    guard case .decimal(let a) = fields["Observed"], case .decimal(let b) = fields["Predicted"],
      let observed = Decimal(string: a), let predicted = Decimal(string: b)
    else { throw HRTError.invalidDocument }
    let difference = observed - predicted
    if let supplied = fields["Residual"] {
      guard case .decimal(let text) = supplied, Decimal(string: text) == difference else {
        throw HRTError.invalidDocument
      }
    }
    var result = fields
    if emitResidual { result["Residual"] = try Wire.numeric(difference.description, "Decimal") }
    return .object(result)
  }
  init(_ data: Data) { bytes = Array(data) }
  var peek: UInt8? { i < bytes.count ? bytes[i] : nil }
  mutating func take(_ b: UInt8) -> Bool {
    if peek == b {
      i += 1
      return true
    }
    return false
  }
  mutating func space() { while let b = peek, [9, 10, 13, 32].contains(b) { i += 1 } }
  mutating func document(bson: Bool = false, root: String = "DataSnapshot") throws -> Wire {
    let node: Wire
    if bson {
      node = try container(root)
    } else {
      node = try value(root)
      space()
    }
    guard i == bytes.count else { throw HRTError.invalidDocument }
    return node
  }
  mutating func string() throws -> String {
    let start = i
    guard take(34) else { throw HRTError.invalidDocument }
    while let b = peek {
      i += 1
      if b == 92 { i += 1 }
      if b == 34 { return try JSONDecoder().decode(String.self, from: Data(bytes[start..<i])) }
    }
    throw HRTError.invalidDocument
  }
  mutating func value(_ field: String) throws -> Wire {
    space()
    let type = field.hasSuffix("?") ? String(field.dropLast()) : field
    if field != type, bytes[i...].starts(with: "null".utf8) {
      i += 4
      return .null
    }
    if let schema = Wire.schema[type] {
      guard take(123) else { throw HRTError.invalidDocument }
      var o = [String: Wire]()
      space()
      if !take(125) {
        repeat {
          space()
          let k = try string()
          space()
          guard let t = schema[k], o[k] == nil, take(58) else { throw HRTError.invalidDocument }
          o[k] = try value(t)
          space()
        } while take(44)
        guard take(125) else { throw HRTError.invalidDocument }
      }
      return try object(o, type: type)
    }
    if type.hasSuffix("[]") {
      guard take(91) else { throw HRTError.invalidDocument }
      var a = [Wire]()
      space()
      if !take(93) {
        repeat {
          a.append(try value(String(type.dropLast(2))))
          space()
        } while take(44)
        guard take(93) else { throw HRTError.invalidDocument }
      }
      return .array(a)
    }
    if peek == 34 { return try Wire.text(string(), type, bson: false) }
    let start = i
    while let b = peek, ![9, 10, 13, 32, 44, 93, 125].contains(b) { i += 1 }
    let token = String(decoding: bytes[start..<i], as: UTF8.self)
    if type == "Boolean", let b = Bool(token) { return .boolean(b) }
    return try Wire.numeric(token, type)
  }
}
