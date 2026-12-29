import Foundation
import HRTDBDomain

private func index<T: Identifiable>(_ rows: [T]) throws -> [UUID: T] where T.ID == UUID {
  var map = [UUID: T]()
  for row in rows {
    guard row.id != .zero, map.updateValue(row, forKey: row.id) == nil else {
      throw HRTError.invalidReference
    }
  }
  return map
}
extension DataSnapshot {
  public func validate() throws {
    try generalVersion.validate()
    guard generalVersion == GeneralVersion() else { throw HRTError.unsupportedVersion }
    let owners = try index(profiles)
    for profile in profiles {
      guard (profile.height == nil) == (profile.heightUnit == nil),
        (profile.weight == nil) == (profile.weightUnit == nil),
        (profile.height ?? 1) > 0, (profile.weight ?? 1) > 0
      else { throw HRTError.invalidDocument }
    }
    func owned<T: Identifiable>(_ rows: [T], _ key: KeyPath<T, UUID>) throws -> [UUID: T]
    where T.ID == UUID {
      guard rows.allSatisfy({ owners[$0[keyPath: key]] != nil }) else {
        throw HRTError.invalidReference
      }
      return try index(rows)
    }
    let meds = try owned(medications, \.profileId)
    let lots = try owned(inventoryLots, \.profileId)
    let logs = try owned(medicationLogs, \.profileId)
    let plans = try owned(medicationPlans, \.profileId)
    let doses = try index(medicationPlans.flatMap(\.doses))
    let reports = try owned(labReports, \.profileId)
    let items = try index(labReports.flatMap(\.items))
    let markers = try index(labMarkers)
    let journals = try owned(journalRecords, \.profileId)
    let events = try owned(medicalEvents, \.profileId)
    let definitions = try owned(symptomDefinitions, \.profileId)
    _ = try owned(bodyMeasurementRecords, \.profileId)
    for record in bodyMeasurementRecords {
      let lengths = [
        (record.height, record.heightUnit), (record.bust, record.bustUnit),
        (record.underbust, record.underbustUnit), (record.waist, record.waistUnit),
        (record.hips, record.hipsUnit),
      ]
      guard record.weight != nil || lengths.contains(where: { $0.0 != nil }),
        (record.weight == nil) == (record.weightUnit == nil), (record.weight ?? 1) > 0,
        lengths.allSatisfy({ value, unit in (value == nil) == (unit == nil) && (value ?? 1) > 0 })
      else { throw HRTError.invalidDocument }
    }
    _ = try owned(generalMeasurementRecords, \.profileId)
    _ = try owned(symptomRecords, \.profileId)
    let models = try owned(personalPkModels, \.profileId)
    _ = try owned(estimationPreferences, \.profileId)
    _ = try index(personalPkModels.flatMap(\.routeAdjustments))
    _ = try index(personalPkModels.flatMap(\.parameters))
    _ = try index(personalPkModels.flatMap(\.observations))
    _ = try index(attachments)
    for medication in medications { try medication.compoundInfo?.validate() }
    for p in medicationPlans {
      for d in p.doses {
        guard d.planId == p.id, meds[d.medicationId]?.profileId == p.profileId, d.quantity > 0,
          d.intervalDays >= 1
        else { throw HRTError.invalidReference }
      }
    }
    for lot in inventoryLots {
      guard meds[lot.medicationId]?.profileId == lot.profileId else {
        throw HRTError.invalidReference
      }
      _ = try lot.remaining
    }
    for m in labMarkers {
      guard m.isBuiltIn == (m.profileId == nil), m.profileId.map({ owners[$0] != nil }) ?? true
      else { throw HRTError.invalidReference }
    }
    func validMarker(_ id: UUID, _ profile: UUID) -> Bool {
      markers[id].map { $0.isBuiltIn || $0.profileId == profile } ?? false
    }
    for r in labReports {
      guard r.items.allSatisfy({ $0.reportId == r.id && validMarker($0.markerId, r.profileId) })
      else { throw HRTError.invalidReference }
    }
    var active = [UUID: Set<String>]()
    for preference in estimationPreferences {
      guard preference.hasValidSettings else { throw HRTError.invalidDocument }
      guard preference.matches(preference.personalPkModelId.flatMap { models[$0] }),
        preference.markerId.map({ validMarker($0, preference.profileId) }) ?? true
      else { throw HRTError.invalidReference }
      if preference.archivedAt == nil,
        !active[preference.profileId, default: []].insert(preference.targetId).inserted
      {
        throw HRTError.invalidDocument
      }
    }
    var series = [UUID: PersonalPkModel]()
    var revisions = [UUID: Set<Int32>]()
    for model in personalPkModels {
      let owner = series[model.seriesId] ?? model
      guard model.hasValidDefinition, owner.profileId == model.profileId,
        owner.targetId == model.targetId,
        revisions[model.seriesId, default: []].insert(model.revision).inserted,
        Set(model.parameters.map(\.name)).count == model.parameters.count,
        Set(model.observations.map(\.labItemId)).count == model.observations.count
      else { throw HRTError.invalidDocument }
      series[model.seriesId] = model
      guard model.markerId.map({ validMarker($0, model.profileId) }) ?? true,
        model.parameters.allSatisfy({ $0.modelId == model.id })
      else { throw HRTError.invalidReference }
      var scopes = Set<[String]>()
      for a in model.routeAdjustments {
        guard a.modelId == model.id,
          a.medicationId.map({ meds[$0]?.profileId == model.profileId }) ?? true
        else { throw HRTError.invalidReference }
        let scope = [
          PkRouteAdjustment.normalizeCode(a.compoundCode), a.route.rawValue,
          a.medicationId?.uuidString ?? "",
        ]
        guard a.hasValidSettings, a.archivedAt != nil || scopes.insert(scope).inserted
        else { throw HRTError.invalidDocument }
      }
      for o in model.observations {
        guard o.modelId == model.id, let item = items[o.labItemId], item.markerId == model.markerId,
          reports[item.reportId]?.profileId == model.profileId
        else { throw HRTError.invalidReference }
      }
    }
    for s in symptomRecords {
      guard definitions[s.symptomDefinitionId]?.profileId == s.profileId,
        s.journalRecordId.map({ journals[$0]?.profileId == s.profileId }) ?? true
      else { throw HRTError.invalidReference }
    }
    for a in attachments {
      guard !a.content.isEmpty,
        [a.labReportId, a.medicationId, a.journalRecordId, a.medicalEventId].compactMap({ $0 })
          .count == 1,
        a.labReportId.flatMap({ reports[$0] }) != nil || a.medicationId.flatMap({ meds[$0] }) != nil
          || a.journalRecordId.flatMap({ journals[$0] }) != nil
          || a.medicalEventId.flatMap({ events[$0] }) != nil
      else { throw HRTError.invalidReference }
    }
    var removed = Set<UUID>()
    for l in medicationLogs {
      let active = l.status == .completed && !l.removal
      guard (l.snapshot != nil) == active,
        l.snapshot.map({ $0.medicationId == l.medicationId }) ?? true
      else { throw HRTError.invalidDose }
      try l.snapshot?.formulation?.validate()
      if active, l.route == .sublingual, (l.sublingualDurationMinutes ?? 0) <= 0 {
        throw HRTError.invalidDose
      }
      if active, l.route == .transdermalGel, (l.administrationSite?.trimmed ?? "").isEmpty {
        throw HRTError.invalidDose
      }
      if let id = l.medicationId {
        guard meds[id]?.profileId == l.profileId else { throw HRTError.invalidReference }
      } else {
        try l.requireDirect()
        guard !l.isDoseUnknown, let snapshot = l.snapshot, snapshot.quantity == l.dose,
          snapshot.unit == l.doseUnit, !snapshot.ingredients.isEmpty,
          snapshot.ingredients.allSatisfy({ ($0.compoundMassMg ?? 0) > 0 })
        else { throw HRTError.invalidDose }
        _ = try snapshot.withDose(l.dose, unit: l.doseUnit)
      }
      if let id = l.inventoryLotId {
        guard active, let lot = lots[id], lot.profileId == l.profileId,
          lot.medicationId == l.medicationId
        else { throw HRTError.invalidReference }
      }
      if let id = l.planDoseId {
        guard let d = doses[id], plans[d.planId]?.profileId == l.profileId,
          d.medicationId == l.medicationId
        else { throw HRTError.invalidReference }
      }
      guard l.removal == (l.startEventId != nil) else { throw HRTError.invalidReference }
      if let id = l.startEventId {
        guard let start = logs[id], start.profileId == l.profileId,
          start.medicationId == l.medicationId,
          start.eventType == (l.eventType == .patchRemoved ? .patchApplied : .implantInserted),
          removed.insert(id).inserted
        else { throw HRTError.invalidReference }
      }
    }
  }
  public mutating func save(_ log: MedicationLog) throws {
    var row = log
    let medication = row.medicationId.flatMap { id in medications.first { $0.id == id } }
    try row.captureDose(medication)
    var copy = self
    if let i = copy.medicationLogs.firstIndex(where: { $0.id == row.id }) {
      copy.medicationLogs[i] = row
    } else {
      copy.medicationLogs.append(row)
    }
    try copy.validate()
    self = copy
  }
}
