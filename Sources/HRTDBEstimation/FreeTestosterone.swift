import Foundation
import HRTDBDomain

extension EstimationResult {
  /// Free T in ng/dL, available for complete total T estimates with an explicit baseline.
  public func freeTestosterone(
    at time: Instant, shbgNmolPerL: Double? = nil, albuminGPerDl: Double? = nil
  ) throws -> Double? {
    guard request.target == .testosterone else { throw HRTError.invalidRequest }
    guard let total = at(time).total else { return nil }
    return try Self.freeTestosterone(
      totalNgPerDl: total, shbgNmolPerL: shbgNmolPerL ?? request.shbgNmolPerL ?? 30,
      albuminGPerDl: albuminGPerDl ?? request.albuminGPerDl ?? 4.3)
  }

  /// Vermeulen binding calculation. Total and free testosterone are both in ng/dL.
  public static func freeTestosterone(
    totalNgPerDl: Double, shbgNmolPerL: Double = 30, albuminGPerDl: Double = 4.3
  ) throws -> Double {
    guard [totalNgPerDl, shbgNmolPerL, albuminGPerDl].allSatisfy({ $0.isFinite && $0 >= 0 })
    else { throw HRTError.invalidRequest }

    // Oyama features/testosterone.ts, with the positive root rationalized near zero.
    let total = totalNgPerDl / 28.84
    let a = 1 + 3.6e-5 * (albuminGPerDl * 1e10 / 66500)
    let b = a + shbgNmolPerL - total
    let root = sqrt(b * b + 4 * a * total)
    return 28.84 * (b >= 0 ? 2 * total / (root + b) : (root - b) / (2 * a))
  }
}
