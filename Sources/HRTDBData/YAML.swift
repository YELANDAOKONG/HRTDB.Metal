import Foundation
import HRTDBDomain

// The protocol forbids implicit strings, anchors and document streams.
// Convert indentation and plain mapping keys to JSON before schema validation.
struct YAML {
  var lines: [(Int, String)]
  var i = 0
  static func flow(_ data: Data) throws -> Data {
    guard let s = String(data: data, encoding: .utf8), !data.starts(with: [239, 187, 191]) else {
      throw HRTError.invalidDocument
    }
    var parser = YAML(lines: [])
    for line in s.split(whereSeparator: { $0 == "\n" || $0 == "\r" || $0 == "\r\n" }) {
      let n = line.prefix(while: { $0 == " " }).count
      let text = line.dropFirst(n).trimmingCharacters(in: .whitespaces)
      if text.isEmpty || text.hasPrefix("#") { continue }
      if text.hasPrefix("- ") {
        parser.lines.append((n, "-"))
        parser.lines.append((n + 2, String(text.dropFirst(2))))
      } else {
        parser.lines.append((n, text))
      }
    }
    guard let first = parser.lines.first else { throw HRTError.invalidDocument }
    if first.1.hasPrefix("{") { return try inline(s) }
    let result = try parser.block(first.0, 0)
    guard parser.i == parser.lines.count else { throw HRTError.invalidDocument }
    return try inline(result)
  }
  static func inline(_ s: String) throws -> Data {
    var result = ""
    var quoted = false
    var escape = false
    var single = false
    var it = s.makeIterator()
    var pending: Character?
    while let c = pending ?? it.next() {
      pending = nil
      if quoted {
        result.append(c)
        if escape {
          escape = false
        } else if c == "\\" {
          escape = true
        } else if c == "\"" {
          quoted = false
        }
      } else if single {
        if c == "'" {
          pending = it.next()
          if pending == "'" {
            result.append("'")
            pending = nil
          } else {
            single = false
            result.append("\"")
          }
        } else {
          if c == "\"" || c == "\\" { result.append("\\") }
          result.append(c)
        }
      } else if c == "'" {
        single = true
        result.append("\"")
      } else if c == "\"" {
        quoted = true
        result.append(c)
      } else if c.isUppercase {
        var word = String(c)
        while let x = it.next() {
          if x.isLetter || x.isNumber {
            word.append(x)
          } else {
            pending = x
            break
          }
        }
        result += pending == ":" ? "\"" + word + "\"" : word
      } else {
        result.append(c)
      }
    }
    guard !quoted, !single else { throw HRTError.invalidDocument }
    return Data(result.utf8)
  }
  mutating func block(_ indent: Int, _ depth: Int) throws -> String {
    guard depth < 32, i < lines.count else { throw HRTError.invalidDocument }
    let array = lines[i].1 == "-"
    var parts = [String]()
    while i < lines.count, lines[i].0 == indent {
      if array && lines[i].1 != "-" { break }
      let line = lines[i].1
      i += 1
      var prefix = ""
      var value = ""
      if array {
        guard line == "-", i < lines.count, lines[i].0 > indent else {
          throw HRTError.invalidDocument
        }
        if lines[i].1.hasPrefix("\"") || lines[i].1.hasPrefix("'") || lines[i].1.hasPrefix("{") {
          value = lines[i].1
          i += 1
        }
      } else {
        guard let split = line.firstIndex(of: ":") else { throw HRTError.invalidDocument }
        prefix = String(line[...split])
        value = String(line[line.index(after: split)...]).trimmed
      }
      if value.isEmpty {
        guard i < lines.count,
          lines[i].0 > indent || (!array && lines[i].0 == indent && lines[i].1 == "-")
        else { throw HRTError.invalidDocument }
        value = try block(lines[i].0, depth + 1)
      }
      parts.append(prefix + value)
    }
    return (array ? "[" : "{") + parts.joined(separator: ",") + (array ? "]" : "}")
  }
}
