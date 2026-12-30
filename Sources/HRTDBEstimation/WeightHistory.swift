import Foundation
import HRTDBDomain

struct WeightHistory: Sendable {
  private let points: [(Instant, Double)]
  private let fallback: Double

  init(_ request: EstimationRequest, logs: [MedicationLog]) throws {
    fallback = request.bodyWeightKg
    var weights: [Instant: Double] = [:]
    func available(_ row: some TrackedRecord) -> Bool {
      row.createdAt <= request.asOf && row.updatedAt <= request.asOf
        && (row.archivedAt.map { $0 > request.asOf } ?? true)
    }
    func add(_ at: Instant, _ kg: Double) throws {
      guard kg.isFinite, kg >= 1, weights[at] == nil || weights[at] == kg else {
        throw HRTError.invalidRequest
      }
      weights[at] = kg
    }
    for row in request.weightHistory where row.profileId == request.profileId && available(row) {
      guard let time = row.time, let weight = row.weight else { continue }
      let at = Instant(date: row.date, time: time)
      guard at <= request.asOf else { continue }
      guard let unit = row.weightUnit else { throw HRTError.invalidRequest }
      try add(at, unit.convert(weight, to: .kilogram).scalar)
    }
    let measured = Set(weights.keys)
    for row in logs where available(row) && !row.isTimestampEstimated && row.status == .completed {
      guard let time = row.time, let kg = row.bodyWeightKg else { continue }
      let at = Instant(date: row.date, time: time)
      if at <= request.asOf && !measured.contains(at) { try add(at, kg.scalar) }
    }
    points = weights.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
  }

  func at(_ time: Instant) -> Double {
    var lo = 0
    var hi = points.count
    while lo < hi {
      let mid = lo + (hi - lo) / 2
      if points[mid].0 <= time { lo = mid + 1 } else { hi = mid }
    }
    return lo == 0 ? fallback : points[lo - 1].1
  }
}
