import Foundation
import HRTDBDomain

public struct LayeredGelParameters: Codable, Sendable, Equatable {
  public var brandName: String
  public var strengthMgPerGram: Decimal
  public var referenceAreaCm2: Double
  public var referenceDoseMg: Double
  public var penetrationRate: Double
  public var surfaceLossRate: Double
  public var reservoirReleaseRate: Double
  public var source: String

  public init(
    brandName: String,
    strengthMgPerGram: Decimal,
    referenceAreaCm2: Double,
    referenceDoseMg: Double,
    penetrationRate: Double,
    surfaceLossRate: Double,
    reservoirReleaseRate: Double,
    source: String
  ) {
    self.brandName = brandName
    self.strengthMgPerGram = strengthMgPerGram
    self.referenceAreaCm2 = referenceAreaCm2
    self.referenceDoseMg = referenceDoseMg
    self.penetrationRate = penetrationRate
    self.surfaceLossRate = surfaceLossRate
    self.reservoirReleaseRate = reservoirReleaseRate
    self.source = source
  }

  enum CodingKeys: String, CodingKey {
    case brandName = "BrandName"
    case strengthMgPerGram = "StrengthMgPerGram"
    case referenceAreaCm2 = "ReferenceAreaCm2"
    case referenceDoseMg = "ReferenceDoseMg"
    case penetrationRate = "PenetrationRate"
    case surfaceLossRate = "SurfaceLossRate"
    case reservoirReleaseRate = "ReservoirReleaseRate"
    case source = "Source"
  }
}
