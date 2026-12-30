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
    _ = try owned(milestones, \.profileId)
    guard milestones.allSatisfy({ !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
      throw HRTError.invalidDocument
    }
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
    _ = try owned(medicationTemplates, \.profileId)
    func validateDefinition(_ dose: DoseDefinition, _ profile: UUID) throws {
      try dose.validate()
      if let id = dose.medicationId, meds[id]?.profileId != profile {
        throw HRTError.invalidReference
      }
    }
    for t in medicationTemplates {
      guard !t.name.trimmed.isEmpty else { throw HRTError.invalidDocument }
      try validateDefinition(t.dose, t.profileId)
    }
    for p in medicationPlans {
      guard !p.name.trimmed.isEmpty, p.startsOn.dayNumber > 0, p.startsOn <= p.endsOn ?? p.startsOn
      else { throw HRTError.invalidDocument }
      for d in p.doses {
        guard d.planId == p.id, d.hasValidRecurrence else { throw HRTError.invalidReference }
        try validateDefinition(d.dose, p.profileId)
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
      guard r.sourceKind == .other ? r.otherSource?.trimmed.isEmpty == false : r.otherSource == nil
      else { throw HRTError.invalidDocument }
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
        model.parameters.allSatisfy({ $0.modelId == model.id && $0.isValid })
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
    var scheduled: [UUID: Set<Instant>] = [:]
    var removed = Set<UUID>()
    for l in medicationLogs {
      let active = l.status == .completed && !l.removal
      guard (l.snapshot != nil) == active,
        l.snapshot.map({ $0.medicationId == l.medicationId }) ?? true
      else { throw HRTError.invalidDose }
      try l.validateDetails()
      if let snapshot = l.snapshot {
        guard snapshot.quantity == l.dose, snapshot.unit == l.doseUnit,
          !snapshot.ingredients.isEmpty,
          (snapshot.patchReleaseMcgPerDay ?? 1) > 0,
          try snapshot.withDose(l.dose, unit: l.doseUnit).ingredients == snapshot.ingredients
        else { throw HRTError.invalidDose }
        for item in snapshot.ingredients {
          guard (item.conversion?.molecularWeight ?? 1) > 0,
            (item.conversion?.parentMolecularWeight ?? 1) > 0
          else { throw HRTError.invalidDose }
          let expected = try item.compoundMassMg.flatMap { try item.conversion?.parentMassMg($0) }
          guard expected == item.activeEquivalentMg else { throw HRTError.invalidDose }
        }
      }
      if let id = l.medicationId, meds[id]?.profileId != l.profileId {
        throw HRTError.invalidReference
      }
      if let id = l.inventoryLotId {
        guard active, let lot = lots[id], lot.profileId == l.profileId,
          lot.medicationId == l.medicationId
        else { throw HRTError.invalidReference }
      }
      if let id = l.planDoseId {
        guard let d = doses[id], plans[d.planId]?.profileId == l.profileId,
          d.dose.medicationId == l.medicationId, let at = l.scheduledAt,
          scheduled[id, default: []].insert(at).inserted
        else { throw HRTError.invalidReference }
      }
      guard l.removal == (l.startEventId != nil) else { throw HRTError.invalidReference }
      if let id = l.startEventId {
        guard let start = logs[id], start.profileId == l.profileId,
          start.medicationId == l.medicationId, start.route == l.route,
          start.eventType == (l.eventType == .patchRemoved ? .patchApplied : .implantInserted),
          removed.insert(id).inserted
        else { throw HRTError.invalidReference }
        guard start.date <= l.date else { throw HRTError.invalidDocument }
        if start.date == l.date, let from = start.time, let until = l.time, from > until {
          throw HRTError.invalidDocument
        }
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
