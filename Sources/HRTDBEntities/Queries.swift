import Foundation
import HRTDBDomain
import SwiftData

extension RecordStore {
  private func current() throws -> StoreReader {
    let context = ModelContext(container)
    context.autosaveEnabled = false
    return try reader(context)
  }

  package func revisionID() throws -> UUID { try current().manifest.revision }

  package func medicationLogs(profileId: UUID, from: LocalDate, through: LocalDate) throws
    -> [MedicationLog]
  {
    guard from <= through else { throw HRTError.invalidRequest }
    let start = from.description
    let end = through.description
    let query = FetchDescriptor<MedicationLogRow>(
      predicate: #Predicate {
        $0.profileLink?.key == profileId && $0.day >= start && $0.day <= end
      })
    return try current().rows(MedicationLogRow.self, query) {
      guard let day = $0.day else { return false }
      return $0.profile == profileId && day >= start && day <= end
    }
  }

  package func attachmentMetadata() throws -> [AttachmentMetadata] {
    try current().attachmentMetadata()
  }

  package func attachment(id: UUID) throws -> Attachment? {
    let query = FetchDescriptor<AttachmentRow>(predicate: #Predicate { $0.key == id })
    return try current().rows(AttachmentRow.self, query) { $0.id == id }.first
  }

  private func index(_ scope: String, _ components: [String]) throws -> Data {
    try FieldCodec(protection: protection, address: "").index(scope, components)
  }

  package func labMarker(profileId: UUID?, code: String) throws -> LabMarker? {
    let token = try index("marker", [profileId?.uuidString ?? "", code])
    let query = FetchDescriptor<LabMarkerRow>(predicate: #Predicate { $0.lookup == token })
    return try current().rows(LabMarkerRow.self, query) { $0.lookup == token }.first
  }

  package func symptomDefinition(profileId: UUID, name: String) throws -> SymptomDefinition? {
    let token = try index("symptom", [profileId.uuidString, name])
    let query = FetchDescriptor<SymptomDefinitionRow>(predicate: #Predicate { $0.lookup == token })
    return try current().rows(SymptomDefinitionRow.self, query) { $0.lookup == token }.first
  }

  package func medicationLog(profileId: UUID, sourceApp: String, externalId: String) throws
    -> MedicationLog?
  {
    let token = try index("medicationLog", [profileId.uuidString, sourceApp, externalId])
    let query = FetchDescriptor<MedicationLogRow>(predicate: #Predicate { $0.lookup == token })
    return try current().rows(MedicationLogRow.self, query) { $0.lookup == token }.first
  }

  package func labReport(profileId: UUID, sourceApp: String, externalId: String) throws
    -> LabReport?
  {
    let token = try index("labReport", [profileId.uuidString, sourceApp, externalId])
    let query = FetchDescriptor<LabReportRow>(predicate: #Predicate { $0.lookup == token })
    return try current().rows(LabReportRow.self, query) { $0.lookup == token }.first
  }

  // Notes have no cross-record invariants. Other changes go through snapshot validation.
  package func updateMedicationLogNotes(id: UUID, notes: String?, expecting revision: UUID) throws
    -> UUID
  {
    let reader = try current()
    var manifest = reader.manifest
    guard manifest.revision == revision else { throw HRTError.conflict }
    let query = FetchDescriptor<MedicationLogRow>(predicate: #Predicate { $0.key == id })
    let records = try reader.rows(MedicationLogRow.self, query) { $0.id == id }
    guard var record = records.first, let row = try reader.context.fetch(query).first,
      let index = manifest.tables["MedicationLog"]?.firstIndex(where: { $0.id == id })
    else { throw HRTError.invalidReference }
    if record.notes == notes { return revision }
    let now = Instant.now
    record.updatedAt = record.updatedAt >= now ? try record.updatedAt.next() : now
    record.notes = notes
    let codec = FieldCodec(protection: protection, address: "MedicationLog/" + id.uuidString)
    row.valueNotes = try codec.encode(notes, "notes")
    row.valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    manifest.tables["MedicationLog"]?[index].digest = try Manifest.digest(record)
    manifest.revision = UUID()
    try commit(manifest, in: reader.context)
    return manifest.revision
  }
}
