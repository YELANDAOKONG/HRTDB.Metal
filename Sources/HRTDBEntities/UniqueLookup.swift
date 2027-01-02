import Foundation
import HRTDBData
import HRTDBDomain
import SwiftData

// Keep the token stable during swaps. Updating its owner avoids transient
// uniqueness conflicts and SwiftData upserts on the encrypted records.
@Model final class UniqueLookup {
  @Attribute(.unique) var token: Data
  var root: UUID

  init(token: Data, root: UUID) {
    self.token = token
    self.root = root
  }

  static func reconcile(_ expected: [Data: UUID], in context: ModelContext, writing: Bool) throws {
    var pending = expected
    for row in try context.fetch(FetchDescriptor<UniqueLookup>()) {
      if let root = pending.removeValue(forKey: row.token) {
        if row.root != root {
          guard writing else { throw HRTError.invalidDocument }
          row.root = root
        }
      } else {
        guard writing else { throw HRTError.invalidDocument }
        context.delete(row)
      }
    }
    guard writing || pending.isEmpty else { throw HRTError.invalidDocument }
    for (token, root) in pending { context.insert(UniqueLookup(token: token, root: root)) }
  }
}

extension FieldCodec {
  // Each entry represents a unique EF index tuple. Omit filtered rows and
  // incomplete external references, which SQLite permits more than once.
  func uniqueLookups(_ snapshot: DataSnapshot) throws -> [Data: UUID] {
    var result = [Data: UUID]()
    func add(_ root: UUID, _ token: Data) throws {
      guard result.updateValue(root, forKey: token) == nil else { throw HRTError.invalidDocument }
    }
    for marker in snapshot.labMarkers {
      try add(marker.id, markerIndex(marker.profileId, marker.code))
    }
    for definition in snapshot.symptomDefinitions {
      try add(definition.id, symptomIndex(definition.profileId, definition.name))
    }
    for report in snapshot.labReports {
      if let app = report.sourceApp, let id = report.externalId {
        try add(report.id, externalIndex(.labReport, report.profileId, app, id))
      }
    }
    for log in snapshot.medicationLogs {
      if let app = log.sourceApp, let id = log.externalId {
        try add(log.id, externalIndex(.medicationLog, log.profileId, app, id))
      }
      if let start = log.startEventId {
        try add(log.id, index("startEvent", [start.uuidString]))
      }
      if let dose = log.planDoseId, let time = log.scheduledAt {
        try add(log.id, index("scheduledDose", [dose.uuidString, String(time.ticks)]))
      }
      for input in log.estimationInputs {
        try add(log.id, index("doseInput", [log.id.uuidString, input.algorithmId, input.name]))
      }
    }
    for preference in snapshot.estimationPreferences {
      if preference.archivedAt == nil {
        try add(preference.id, preferenceIndex(preference.profileId, preference.targetId))
      }
      for setting in preference.settings {
        try add(
          preference.id, index("preferenceSetting", [preference.id.uuidString, setting.name]))
      }
    }
    for model in snapshot.personalPkModels {
      let owner = model.id.uuidString
      try add(model.id, revisionIndex(model.seriesId, model.revision))
      for adjustment in model.routeAdjustments {
        if adjustment.archivedAt == nil {
          try add(
            model.id,
            index(
              "routeAdjustment",
              [
                owner, PkRouteAdjustment.normalizeCode(adjustment.compoundCode),
                adjustment.route.rawValue, adjustment.medicationId?.uuidString ?? "",
              ]))
        }
        for setting in adjustment.settings {
          try add(model.id, index("routeSetting", [adjustment.id.uuidString, setting.name]))
        }
      }
      for parameter in model.parameters {
        try add(model.id, index("parameter", [owner, parameter.name]))
        for cell in parameter.values {
          try add(
            model.id,
            index(
              "parameterCell",
              [
                parameter.id.uuidString, cell.at.map { String($0.ticks) } ?? "",
                String(cell.row), String(cell.column),
              ]))
        }
      }
      for observation in model.observations {
        try add(model.id, index("observation", [owner, observation.labItemId.uuidString]))
      }
    }
    return result
  }

  func preferenceIndex(_ profile: UUID, _ target: String) throws -> Data {
    try index("activePreference", [profile.uuidString, target])
  }

  func revisionIndex(_ series: UUID, _ revision: Int32) throws -> Data {
    try index("modelRevision", [series.uuidString, String(revision)])
  }
}
