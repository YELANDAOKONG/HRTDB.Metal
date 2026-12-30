import Foundation
import HRTDBDomain

extension DataSnapshot {
  /// Includes archived products. Searches both the product code for the substance and its formulation.
  public func medications(profileId: UUID, containing substanceCode: String) -> [Medication] {
    let code = PkRouteAdjustment.normalizeCode(substanceCode)
    guard !code.isEmpty else { return [] }
    return medications.filter { product in
      product.profileId == profileId
        && (product.substanceCode.map(PkRouteAdjustment.normalizeCode) == code
          || product.compoundInfo?.ingredients.contains(where: {
            $0.substanceCode.map(PkRouteAdjustment.normalizeCode) == code
          }) == true)
    }
  }

  /// Searches captured ingredients independently of subsequent edits to the product.
  public func medicationLogs(profileId: UUID, containing substanceCode: String) -> [MedicationLog] {
    let code = PkRouteAdjustment.normalizeCode(substanceCode)
    guard !code.isEmpty else { return [] }
    return medicationLogs.filter { log in
      log.profileId == profileId
        && log.snapshot?.ingredients.contains(where: {
          $0.code.map(PkRouteAdjustment.normalizeCode) == code
        }) == true
    }
  }
}
