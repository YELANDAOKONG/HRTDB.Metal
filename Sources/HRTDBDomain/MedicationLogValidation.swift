import Foundation

extension MedicationLog {
  public func validateDetails() throws {
    func require(_ condition: Bool) throws {
      guard condition else { throw HRTError.invalidDose }
    }
    try administration.validate(for: route)
    try plannedDose?.validate()
    try require(
      (planDoseId == nil) == (plannedDose == nil) && (plannedDose == nil) == (scheduledAt == nil))
    try require(plannedDose == nil || plannedDose?.medicationId == medicationId)
    try require((bodyWeightKg ?? 1) > 0 && (status == .deferred) == (deferredUntil != nil))
    if let scheduledAt, let deferredUntil { try require(deferredUntil > scheduledAt) }
    try require(
      removal == (startEventId != nil) && startEventId != id && (!removal || planDoseId == nil))
    if status != .completed || removal {
      try require(administration == AdministrationDetails() && estimationInputs.isEmpty)
    }
    var inputs: [String: Set<String>] = [:]
    for input in estimationInputs {
      try require(
        !input.algorithmId.isEmpty && input.algorithmId == input.algorithmId.trimmed
          && !input.name.isEmpty && input.name == input.name.trimmed
          && input.unit?.trimmed.isEmpty != true
          && inputs[input.algorithmId, default: []].insert(input.name).inserted)
    }
    if status != .completed {
      try require(
        eventType == .administration && dose == nil && doseUnit == nil && !isDoseEstimated
          && !isDoseUnknown && (medicationId != nil || plannedDose != nil))
      return
    }
    if isDoseUnknown {
      try require(
        medicationId != nil && eventType == .administration && !isDoseEstimated && dose == nil
          && doseUnit == nil)
    }
    switch eventType {
    case .administration:
      try require(
        route != .implant && route != .transdermalPatch && doseUnit != .implant
          && doseUnit != .patch)
      try require(
        isDoseUnknown || (medicationId == nil && dose == nil && doseUnit == nil)
          || ((dose ?? 0) > 0 && doseUnit != nil))
    case .patchApplied: try require(route == .transdermalPatch && dose == 1 && doseUnit == .patch)
    case .implantInserted: try require(route == .implant && dose == 1 && doseUnit == .implant)
    case .patchRemoved, .implantRemoved:
      try require(
        route == (eventType == .patchRemoved ? .transdermalPatch : .implant) && dose == nil
          && doseUnit == nil && !isDoseEstimated)
    }
  }
}
