import Foundation

public enum HRTError: Error, Equatable {
  case invalidTime, invalidDose, invalidStock, invalidReference, invalidDocument,
    unsupportedVersion, incompatibleUnits, invalidRequest, unsupportedFormat, conflict
}

public protocol CalendarValue: Codable, Sendable, Hashable, Comparable, CustomStringConvertible {
  init(_ text: String) throws
}
extension CalendarValue {
  public init(from decoder: any Decoder) throws {
    try self.init(decoder.singleValueContainer().decode(String.self))
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.singleValueContainer()
    try c.encode(description)
  }
  public static func < (a: Self, b: Self) -> Bool { a.description < b.description }
}

public struct LocalDate: CalendarValue {
  public let description: String
  package let dayNumber: Int
  public init(_ text: String) throws {
    guard let m = text.wholeMatch(of: /([0-9]{4})-([0-9]{2})-([0-9]{2})/), let y = Int(m.1),
      let month = Int(m.2), let d = Int(m.3), y > 0, (1...12).contains(month)
    else { throw HRTError.invalidTime }
    let leap = y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)
    let days = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    guard (1...days[month - 1]).contains(d) else { throw HRTError.invalidTime }
    let n = y - 1
    dayNumber = n * 365 + n / 4 - n / 100 + n / 400 + days.prefix(month - 1).reduce(0, +) + d - 1
    description = text
  }
  public var weekday: DayOfWeek { DayOfWeek.allCases[(dayNumber + 1) % 7] }
}
public struct LocalTime: CalendarValue {
  public static let midnight = LocalTime()
  private init() {
    description = "00:00:00.0000000"
    ticks = 0
  }
  public let description: String
  let ticks: Int64
  public init(_ text: String) throws {
    guard let m = text.wholeMatch(of: /([0-9]{2}):([0-9]{2}):([0-9]{2})\.([0-9]{7})/),
      let h = Int64(m.1), let min = Int64(m.2), let s = Int64(m.3), let f = Int64(m.4), h < 24,
      min < 60, s < 60
    else { throw HRTError.invalidTime }
    description = text
    ticks = (h * 3600 + min * 60 + s) * 10_000_000 + f
  }
}
/// UTC ticks since 0001-01-01. Date is used only at the Apple API boundary.
public struct Instant: CalendarValue {
  public let ticks: Int64
  package static let day: Int64 = 864_000_000_000
  public static var now: Self {
    Self(ticks: Int64((Date.now.timeIntervalSince1970 * 1e7).rounded()) + 621_355_968_000_000_000)
  }
  init(ticks: Int64) { self.ticks = ticks }
  public init(date: LocalDate, time: LocalTime) {
    ticks = Int64(date.dayNumber) * Self.day + time.ticks
  }
  public init(_ text: String) throws {
    guard
      let m = text.wholeMatch(
        of: /([0-9-]{10})T([0-9:]{8})(?:\.([0-9]{1,7}))?(Z|[+-][0-9]{2}:[0-9]{2})/)
    else { throw HRTError.invalidTime }
    let d = try LocalDate(String(m.1))
    let t = try LocalTime(String(m.2) + "." + String((String(m.3 ?? "") + "0000000").prefix(7)))
    var offset: Int64 = 0
    if m.4 != "Z" {
      guard let h = Int64(m.4.dropFirst().prefix(2)), let min = Int64(m.4.suffix(2)), min < 60,
        h * 60 + min <= 840
      else { throw HRTError.invalidTime }
      offset = (m.4.first == "+" ? 1 : -1) * (h * 60 + min) * 600_000_000
    }
    ticks = Int64(d.dayNumber) * Self.day + t.ticks - offset
    guard ticks >= 0, ticks < 3_652_059 * Self.day else { throw HRTError.invalidTime }
  }
  public var date: Date {
    Date(timeIntervalSince1970: Double(ticks - 621_355_968_000_000_000) / 1e7)
  }
  public static func < (a: Self, b: Self) -> Bool { a.ticks < b.ticks }
  public var description: String {
    // Decompose Gregorian days into March-based 400-year eras.
    let z = Int(ticks / Self.day) + 306
    let era = z / 146097
    let r = z % 146097
    let y = (r - r / 1460 + r / 36524 - r / 146096) / 365
    let doy = r - (365 * y + y / 4 - y / 100)
    let mp = (5 * doy + 2) / 153
    let d = doy - (153 * mp + 2) / 5 + 1
    let month = mp < 10 ? mp + 3 : mp - 9
    let s = Int(ticks % Self.day / 10_000_000)
    return String(
      format: "%04d-%02d-%02dT%02d:%02d:%02d.%07dZ", era * 400 + y + (month <= 2 ? 1 : 0), month, d,
      s / 3600, s / 60 % 60, s % 60, Int(ticks % 10_000_000))
  }
}

extension Instant {
  public init(_ date: Date) throws {
    guard let delta = Int64(exactly: (date.timeIntervalSince1970 * 1e7).rounded()),
      delta >= -621_355_968_000_000_000, delta < 2_534_023_008_000_000_000
    else { throw HRTError.invalidTime }
    self.init(ticks: delta + 621_355_968_000_000_000)
  }
  package func next() throws -> Instant {
    guard ticks < 3_652_059 * Self.day - 1 else { throw HRTError.invalidTime }
    return Instant(ticks: ticks + 1)
  }
}
