import Foundation
import HRTDBDomain

extension Data {
  fileprivate mutating func put<T: FixedWidthInteger>(_ n: T) {
    Swift.withUnsafeBytes(of: n.littleEndian) { append(contentsOf: $0) }
  }
  fileprivate mutating func length(_ n: Int) throws {
    guard let v = Int32(exactly: n) else { throw HRTError.invalidDocument }
    put(v)
  }
}
extension Wire {
  // G29 uses scientific notation for nonzero magnitudes below 1e-4.
  private static func g29(_ raw: String) -> String {
    let sign = raw.first == "-" ? "-" : ""
    let digits = raw.dropFirst(sign.count)
    guard digits.hasPrefix("0.0000") else { return raw }
    let fraction = digits.dropFirst(2)
    let significant = fraction.drop(while: { $0 == "0" })
    guard let first = significant.first else { return "0" }
    let exponent = fraction.count - significant.count + 1
    let mantissa =
      String(first) + (significant.count > 1 ? "." + String(significant.dropFirst()) : "")
    return sign + mantissa + String(format: "E-%02d", exponent)
  }
  func bson() throws -> Data {
    let fields: [(String, Wire)]
    switch self {
    case .object(let o): fields = o.sorted { $0.key < $1.key }
    case .array(let a): fields = a.enumerated().map { (String($0.offset), $0.element) }
    default: throw HRTError.invalidDocument
    }
    var data = Data()
    for (key, v) in fields {
      func header(_ tag: UInt8) {
        data.append(tag)
        data.append(contentsOf: key.utf8)
        data.append(0)
      }
      switch v {
      case .object:
        header(3)
        data.append(try v.bson())
      case .array:
        header(4)
        data.append(try v.bson())
      case .bytes(let b):
        header(5)
        try data.length(b.count)
        data.append(0)
        data.append(b)
      case .string(let raw), .decimal(let raw):
        let s: String
        if case .decimal = v { s = Self.g29(raw) } else { s = raw }
        header(2)
        try data.length(s.utf8.count + 1)
        data.append(contentsOf: s.utf8)
        data.append(0)
      case .boolean(let b):
        header(8)
        data.append(b ? 1 : 0)
      case .integer(let n):
        header(16)
        data.put(n)
      case .real(let d):
        header(1)
        data.put(d.bitPattern)
      case .null: header(10)
      }
    }
    var result = Data()
    try result.length(data.count + 5)
    result.append(data)
    result.append(0)
    return result
  }
}
extension WireParser {
  mutating func read(_ count: Int) throws -> ArraySlice<UInt8> {
    guard count >= 0, count <= bytes.count - i else { throw HRTError.invalidDocument }
    defer { i += count }
    return bytes[i..<(i + count)]
  }
  mutating func number<T: FixedWidthInteger>(_ type: T.Type) throws -> T {
    try read(MemoryLayout<T>.size).withUnsafeBytes { T(littleEndian: $0.loadUnaligned(as: T.self)) }
  }
  mutating func container(_ field: String) throws -> Wire {
    let start = i
    let size = Int(try number(Int32.self))
    guard size >= 5, size <= bytes.count - start else { throw HRTError.invalidDocument }
    let end = start + size - 1
    let array = field.hasSuffix("[]")
    var map = [String: Wire]()
    var list = [Wire]()
    while i < end {
      let tag = bytes[i]
      i += 1
      guard let stop = bytes[i..<end].firstIndex(of: 0),
        let key = String(bytes: bytes[i..<stop], encoding: .utf8)
      else { throw HRTError.invalidDocument }
      i = stop + 1
      let raw: String
      if array {
        guard key == String(list.count) else { throw HRTError.invalidDocument }
        raw = String(field.dropLast(2))
      } else {
        guard let t = Wire.schema[field]?[key], map[key] == nil else {
          throw HRTError.invalidDocument
        }
        raw = t
      }
      let type = raw.hasSuffix("?") ? String(raw.dropLast()) : raw
      let v: Wire
      switch tag {
      case 10 where raw != type: v = .null
      case 3 where Wire.schema[type] != nil, 4 where type.hasSuffix("[]"): v = try container(type)
      case 1 where type == "Double":
        let d = Double(bitPattern: try number(UInt64.self))
        guard d.isFinite else { throw HRTError.invalidDocument }
        v = .real(d)
      case 2:
        let size = Int(try number(Int32.self))
        guard size > 0, let s = String(bytes: try read(size - 1), encoding: .utf8), take(0) else {
          throw HRTError.invalidDocument
        }
        v = try Wire.text(s, type, bson: true)
      case 5 where type == "Bytes":
        let size = Int(try number(Int32.self))
        guard take(0) else { throw HRTError.invalidDocument }
        v = .bytes(Data(try read(size)))
      case 8 where type == "Boolean":
        guard let b = peek, b < 2 else { throw HRTError.invalidDocument }
        i += 1
        v = .boolean(b == 1)
      case 16 where type == "Int32": v = .integer(try number(Int32.self))
      default: throw HRTError.invalidDocument
      }
      if array { list.append(v) } else { map[key] = v }
    }
    guard i == end, take(0) else { throw HRTError.invalidDocument }
    return array ? .array(list) : try object(map, type: field)
  }
}
