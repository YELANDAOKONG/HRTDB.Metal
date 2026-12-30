import Foundation

/// Nonnegative interval with 100 ns resolution, encoded in invariant .NET constant format.
public struct TimeSpan: CalendarValue {
  public let ticks: Int64
  public init(ticks: Int64) throws {
    guard ticks >= 0 else { throw HRTError.invalidTime }
    self.ticks = ticks
  }
  public init(_ text: String) throws {
    guard
      let m = text.wholeMatch(
        of: /(?:([0-9]{1,8})\.)?([0-9]{2}:[0-9]{2}:[0-9]{2})(?:\.([0-9]{1,7}))?/),
      let days = Int64(m.1 ?? "0")
    else { throw HRTError.invalidTime }
    let clock = try LocalTime(String(m.2) + "." + String((String(m.3 ?? "") + "0000000").prefix(7)))
    guard days <= (Int64.max - clock.ticks) / Instant.day else { throw HRTError.invalidTime }
    ticks = days * Instant.day + clock.ticks
  }
  public static func < (lhs: Self, rhs: Self) -> Bool { lhs.ticks < rhs.ticks }
  public var description: String {
    let days = ticks / Instant.day
    let seconds = Int(ticks % Instant.day / 10_000_000)
    let fraction = Int(ticks % 10_000_000)
    return (days == 0 ? "" : "\(days).")
      + String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
      + (fraction == 0 ? "" : String(format: ".%07d", fraction))
  }
}
