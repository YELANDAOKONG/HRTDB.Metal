import Foundation
import HRTDBDomain

extension Decimal { var scalar: Double { NSDecimalNumber(decimal: self).doubleValue } }
extension Instant {
  func hours(since start: Instant) -> Double { Double(ticks - start.ticks) / 36e9 }
}
extension RouteOfAdministration {
  var depot: Bool { isSpecifiedInjection }
}
enum Kinetics {
  static func integral(_ a: Double, _ b: Double, _ t: Double) -> Double {
    let d = abs(a - b)
    return exp(-min(a, b) * t) * (d == 0 ? t : -expm1(-d * t) / d)
  }
  static func chain(_ t: Double, _ absorption: Double, _ hydrolysis: Double, _ elimination: Double)
    -> Double
  {
    guard t > 0, absorption > 0 else { return 0 }
    if hydrolysis == 0 { return absorption * integral(absorption, elimination, t) }
    let rates = [absorption, hydrolysis, elimination].sorted()
    let a = rates[0]
    let b = rates[1]
    let c = rates[2]
    if (c - a) * t >= 0.5 {
      return absorption * hydrolysis * (integral(a, b, t) - integral(b, c, t)) / (c - a)
    }
    // A centered series avoids cancellation near repeated rates.
    let mean = (a + b + c) / 3
    let u = (mean - a) * t
    let v = (mean - b) * t
    let w = (mean - c) * t
    var x = 1.0
    var y = 1.0
    var z = 1.0
    var f = 2.0
    var sum = 0.5
    for j in 1..<20 {
      x *= u
      y = x + v * y
      z = y + w * z
      f *= Double(j + 2)
      sum += z / f
    }
    return absorption * hydrolysis * t * t * exp(-mean * t) * sum
  }
}
public struct AppliedGelParameters: Sendable {
  public let product: LayeredGelParameters
  public let area, penetration, loss, release: Double
  public let wash: Double?
  func fraction(_ hours: Double, _ elimination: Double) -> Double {
    let surface = penetration + loss
    let t = min(hours, wash ?? hours)
    let central = penetration / surface * Kinetics.chain(t, surface, release, elimination)
    if hours <= t { return central }
    let reservoir = penetration * Kinetics.integral(surface, release, t)
    return central * exp(-elimination * (hours - t)) + reservoir
      * Kinetics.chain(hours - t, release, 0, elimination)
  }
}
public struct AppliedDoseParameters: Sendable {
  public let logId: UUID
  public let at: Instant
  public internal(set) var parameters: RouteParameters
  /// Input in mg, or mg/hour for a constant-rate patch.
  public let amount: Double
  public var activeMassMg: Double? { patchInputMgPerHour == nil ? amount : nil }
  public var patchInputMgPerHour: Double? {
    parameters.route == .transdermalPatch && parameters.fastRate == 0 ? amount : nil
  }
  public let wearHours: Double?
  let wearCutoff: Instant?
  /// Implant load divided by its full release duration, before exposure scaling.
  public let implantInputMgPerHour: Double?
  /// Modeled implant delivery window in hours, capped by a known removal.
  public let implantReleaseHours: Double?
  public let gel: AppliedGelParameters?
  public let adjustment: RouteAdjustment?
  public let topicalExposure: Double
  public var exposureMultiplier: Double { topicalExposure * (adjustment?.exposureMultiplier ?? 1) }
  func concentration(_ time: Instant, _ scale: Double, _ kg: Double) -> Double {
    let t = time.hours(since: at)
    if t <= 0 { return 0 }
    let p = parameters
    let e = p.eliminationRate
    let fraction: Double
    if let gel {
      fraction = gel.fraction(t, e)
    } else if p.route == .transdermalPatch || implantReleaseHours != nil {
      let delivery = min(t, implantReleaseHours ?? wearHours ?? wearCutoff?.hours(since: at) ?? t)
      let input =
        p.fastRate == 0
        ? -expm1(-e * delivery) / e
        : Kinetics.chain(delivery, p.fastRate, 0, e)
      fraction = p.fastExposure * input * exp(-e * (t - delivery))
    } else {
      let k = p.route.depot ? scale : 1
      let fast = Kinetics.chain(
        t - p.fastLagHours, p.fastRate * k, p.hydrolysisRate, p.fastEliminationRate ?? e)
      let slow = Kinetics.chain(
        t, p.slowRate * k, p.slowTransitRate ?? (p.route == .sublingual ? 0 : p.hydrolysisRate), e)
      let recycled = p.fastFraction < 1 ? p.swallowedRecyclingExposure : 0
      fraction =
        p.fastFraction * p.fastExposure * fast + ((1 - p.fastFraction) * p.slowExposure + recycled)
        * slow
    }
    let unitsPerMgPerLiter: Double =
      switch p.target {
      case .estradiol: 1e6
      case .testosterone: 1e5
      case .cyproteroneAcetate, .bicalutamide: 1e3
      }
    let volumeLiters = p.fixedVolumeLiters ?? p.litersPerKg * kg
    return (implantInputMgPerHour ?? amount) * fraction * exposureMultiplier * unitsPerMgPerLiter
      / volumeLiters
  }
}
