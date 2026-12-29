import Foundation
import HRTDBData
import HRTDBDomain

private func require(_ condition: Bool) throws {
  if !condition { throw HRTError.invalidDocument }
}
private func ordered<T: Comparable>(_ a: T?, _ b: T?) -> Bool {
  guard let a, let b else { return true }
  return a <= b
}
private func distinct<T: Hashable>(_ keys: [T]) throws {
  try require(Set(keys).count == keys.count)
}

extension DataSnapshot {
  func validateModelHistory(_ prior: Self) throws {
    let currentProfiles = Set(profiles.map(\.id))
    let byId = Dictionary(grouping: personalPkModels, by: \.id)
    let bySeries = Dictionary(grouping: personalPkModels, by: \.seriesId)
    for previous in prior.personalPkModels {
      if let owner = bySeries[previous.seriesId]?.first {
        guard owner.profileId == previous.profileId, owner.targetId == previous.targetId
        else { throw HRTError.conflict }
      }
      guard previous.fittedAt != nil, currentProfiles.contains(previous.profileId) else { continue }
      guard var current = byId[previous.id]?.first else { throw HRTError.conflict }
      current.archivedAt = previous.archivedAt
      current.notes = previous.notes
      current.updatedAt = previous.updatedAt
      guard current == previous else { throw HRTError.conflict }
    }
  }

  mutating func prepare(_ prior: Self) throws {
    let now = Instant.now
    func touch<T: TrackedRecord>(_ rows: inout [T], _ old: [T]) throws {
      let lookup = Dictionary(uniqueKeysWithValues: old.map { ($0.id, $0) })
      for i in rows.indices {
        let previous = lookup[rows[i].id]
        if rows[i] == previous { continue }
        if let previous {
          guard rows[i].updatedAt == previous.updatedAt else { throw HRTError.conflict }
          rows[i].createdAt = previous.createdAt
          rows[i].updatedAt = previous.updatedAt >= now ? try previous.updatedAt.next() : now
        } else {
          if rows[i].createdAt.ticks == 0 { rows[i].createdAt = now }
          rows[i].updatedAt = now
        }
      }
    }
    let oldLogs = Dictionary(uniqueKeysWithValues: prior.medicationLogs.map { ($0.id, $0) })
    for i in medicationLogs.indices {
      let log = medicationLogs[i]
      let old = oldLogs[log.id]
      if old == log { continue }
      if let old, old.medicationId == log.medicationId, old.medicationId != nil,
        let original = old.snapshot
      {
        medicationLogs[i].snapshot = original
      }
      let product = medications.first { $0.id == log.medicationId }
      try medicationLogs[i].captureDose(product)
    }
    let removed = Set(prior.journalRecords.map(\.id)).subtracting(journalRecords.map(\.id))
    for i in symptomRecords.indices {
      if let id = symptomRecords[i].journalRecordId, removed.contains(id) {
        symptomRecords[i].journalRecordId = nil
      }
    }
    for i in medicationPlans.indices {
      let id = medicationPlans[i].id
      try touch(&medicationPlans[i].doses, prior.medicationPlans.first { $0.id == id }?.doses ?? [])
    }
    for i in labReports.indices {
      let id = labReports[i].id
      let old = prior.labReports.first { $0.id == id }?.items ?? []
      for j in labReports[i].items.indices {
        var item = labReports[i].items[j]
        let original = old.first { $0.id == item.id }
        guard original != item else { continue }
        if let original, original.calibrationReview == .reviewed,
          item.calibrationReview == .reviewed,
          original.value != item.value || original.unit != item.unit
            || original.markerId != item.markerId || original.reportedUnit != item.reportedUnit
        {
          item.calibrationReview = .unreviewed
        }
        if item.calibrationReview == .unreviewed {
          item.reviewedAt = nil
        } else if item.reviewedAt == nil || original?.calibrationReview != item.calibrationReview {
          item.reviewedAt = now
        }
        labReports[i].items[j] = item
      }
      try touch(&labReports[i].items, old)
    }
    try validateModelHistory(prior)
    let items = labReports.filter { $0.archivedAt == nil }.flatMap(\.items)
    try touch(&estimationPreferences, prior.estimationPreferences)
    for i in personalPkModels.indices {
      let model = personalPkModels[i]
      let old = prior.personalPkModels.first { $0.id == model.id }
      for point in model.observations where old?.observations.contains(point) != true {
        guard let item = items.first(where: { $0.id == point.labItemId }),
          item.markerId == model.markerId, item.calibrationReview != .excluded,
          item.archivedAt == nil, item.value != nil
        else { throw HRTError.invalidReference }
      }
      try touch(&personalPkModels[i].routeAdjustments, old?.routeAdjustments ?? [])
      try touch(&personalPkModels[i].observations, old?.observations ?? [])
      try touch(&personalPkModels[i].parameters, old?.parameters ?? [])
    }
    try touch(&profiles, prior.profiles)
    try touch(&medications, prior.medications)
    try touch(&medicationLogs, prior.medicationLogs)
    try touch(&medicationPlans, prior.medicationPlans)
    try touch(&inventoryLots, prior.inventoryLots)
    try touch(&labMarkers, prior.labMarkers)
    try touch(&labReports, prior.labReports)
    try touch(&bodyMeasurementRecords, prior.bodyMeasurementRecords)
    try touch(&generalMeasurementRecords, prior.generalMeasurementRecords)
    try touch(&journalRecords, prior.journalRecords)
    try touch(&medicalEvents, prior.medicalEvents)
    try touch(&symptomDefinitions, prior.symptomDefinitions)
    try touch(&symptomRecords, prior.symptomRecords)
    try touch(&attachments, prior.attachments)
    try touch(&personalPkModels, prior.personalPkModels)
  }
  func validateForStorage() throws {
    try distinct(labMarkers.map { [$0.profileId?.uuidString ?? "", $0.code] })
    try distinct(symptomDefinitions.map { [$0.profileId.uuidString, $0.name] })
    try distinct(
      medicationLogs.compactMap { l -> [String]? in
        guard let id = l.planDoseId, let time = l.scheduledAt else { return nil }
        return [id.uuidString, time.description]
      })
    func source(_ owner: UUID, _ app: String?, _ id: String?) -> [String]? {
      guard let app, let id else { return nil }
      return [owner.uuidString, app, id]
    }
    try distinct(medicationLogs.compactMap { source($0.profileId, $0.sourceApp, $0.externalId) })
    try distinct(labReports.compactMap { source($0.profileId, $0.sourceApp, $0.externalId) })
    for m in medications { try require((m.patchReleaseMcgPerDay ?? 1) > 0) }
    let logs = Dictionary(uniqueKeysWithValues: medicationLogs.map { ($0.id, $0) })
    for l in medicationLogs {
      try l.validateForStorage()
      if let id = l.startEventId, let start = logs[id] {
        try require(l.date > start.date || (l.date == start.date && ordered(start.time, l.time)))
      }
    }
    for p in medicationPlans {
      try require(
        !p.name.trimmed.isEmpty && p.startsOn.dayNumber > 0 && ordered(p.startsOn, p.endsOn))
      for d in p.doses { try require(ordered(d.effectiveFrom, d.effectiveThrough)) }
    }
    for lot in inventoryLots {
      try require((lot.lowStockThreshold ?? 0) >= 0 && ordered(lot.openedOn, lot.expiresOn))
    }
    for m in medicalEvents {
      try require(!m.title.trimmed.isEmpty && m.date.dayNumber > 0 && ordered(m.date, m.endDate))
    }
    for d in symptomDefinitions { try require(!d.name.trimmed.isEmpty) }
    for s in symptomRecords {
      try require(
        s.startedAt.ticks > 0 && ordered(s.startedAt, s.endedAt)
          && (0...10).contains(s.severity ?? 0))
    }
    for a in attachments {
      try require(!a.fileName.trimmed.isEmpty && !a.contentType.trimmed.isEmpty)
    }
    for m in personalPkModels {
      try require(
        !m.modelName.trimmed.isEmpty && !m.modelVersion.trimmed.isEmpty && m.revision >= 1
          && (m.fittedAt != nil) == (m.fitMethod?.trimmed.isEmpty == false))
      try distinct(m.parameters.map(\.name))
      try distinct(m.observations.map(\.labItemId))
      for p in m.parameters { try require(!p.name.trimmed.isEmpty && !p.unit.trimmed.isEmpty) }
      for o in m.observations { try require(!o.unit.trimmed.isEmpty && o.collectedAt.ticks > 0) }
    }
    for j in journalRecords { try require((0...1).contains(j.moodScore ?? 0)) }
    for m in labMarkers {
      try require(
        !m.code.trimmed.isEmpty && !m.displayName.trimmed.isEmpty
          && (m.defaultUnit != nil) != (m.customUnit?.trimmed.isEmpty == false))
    }
    for r in labReports {
      try require(r.reportTime == nil || r.reportDate != nil)
      for i in r.items {
        try require(
          (i.detectionLimit ?? 0) >= 0 && (i.quantificationLimit ?? 0) >= 0
            && ordered(i.detectionLimit, i.quantificationLimit)
            && ordered(i.refRangeLow, i.refRangeHigh))
        try require(
          i.value == nil
            ? i.reportedValue?.trimmed.isEmpty == false
            : i.unit != nil || i.reportedUnit?.trimmed.isEmpty == false)
      }
    }
  }
}

extension MedicationLog {
  fileprivate func validateForStorage() throws {
    try require((scheduledDose == nil) == (scheduledDoseUnit == nil) && (scheduledDose ?? 1) > 0)
    try require(planDoseId == nil || (scheduledAt != nil && scheduledDose != nil))
    try require((status == .deferred) == (deferredUntil != nil))
    if let scheduledAt, let deferredUntil { try require(deferredUntil > scheduledAt) }
    if let patchReleaseMcgPerDay {
      try require(eventType == .patchApplied && patchReleaseMcgPerDay > 0)
    }
    if let plannedWearHours { try require(eventType == .patchApplied && plannedWearHours > 0) }
    if let gelAreaCm2 { try require(route == .transdermalGel && gelAreaCm2 > 0) }
    if let gelWashAfterHours { try require(route == .transdermalGel && gelWashAfterHours >= 0) }
    if let sublingualDurationMinutes {
      try require(route == .sublingual && sublingualDurationMinutes > 0)
    }
    if status != .completed {
      try require(
        eventType == .administration && dose == nil && doseUnit == nil && !isDoseEstimated
          && !isDoseUnknown && administrationSite == nil && gelAreaCm2 == nil
          && gelWashAfterHours == nil && sublingualDurationMinutes == nil)
      return
    }
    if isDoseUnknown {
      try require(
        eventType == .administration && !isDoseEstimated && dose == nil && doseUnit == nil)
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
