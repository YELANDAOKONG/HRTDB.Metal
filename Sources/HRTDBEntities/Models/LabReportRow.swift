import Foundation
import HRTDBDomain
import SwiftData

@Model final class LabReportRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueCollectionDate: Data = Data()
  var valueCollectionTime: Data = Data()
  var valueReportDate: Data = Data()
  var valueReportTime: Data = Data()
  var valueSpecimen: Data = Data()
  var valueSourceKind: Data = Data()
  var valueOtherSource: Data = Data()
  var valueLocation: Data = Data()
  var valueAssayMethod: Data = Data()
  var valueSourceText: Data = Data()
  var valueSourceApp: Data = Data()
  var valueExternalId: Data = Data()
  var valueLaboratory: Data = Data()
  var valueNotes: Data = Data()
  @Relationship(deleteRule: .cascade, inverse: \LabItemRow.owner) var items: [LabItemRow] = []
  #Index<LabReportRow>([\.lookup])
  var lookup: Data?

  init(key: UUID) { self.key = key }

  func write(_ record: LabReport, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueCollectionDate = try codec.encode(record.collectionDate, "collectionDate")
    valueCollectionTime = try codec.encode(record.collectionTime, "collectionTime")
    valueReportDate = try codec.encode(record.reportDate, "reportDate")
    valueReportTime = try codec.encode(record.reportTime, "reportTime")
    valueSpecimen = try codec.encode(record.specimen, "specimen")
    valueSourceKind = try codec.encode(record.sourceKind, "sourceKind")
    valueOtherSource = try codec.encode(record.otherSource, "otherSource")
    valueLocation = try codec.encode(record.location, "location")
    valueAssayMethod = try codec.encode(record.assayMethod, "assayMethod")
    valueSourceText = try codec.encode(record.sourceText, "sourceText")
    valueSourceApp = try codec.encode(record.sourceApp, "sourceApp")
    valueExternalId = try codec.encode(record.externalId, "externalId")
    valueLaboratory = try codec.encode(record.laboratory, "laboratory")
    valueNotes = try codec.encode(record.notes, "notes")
    for old in items { graph.context.delete(old) }
    items = try record.items.enumerated().map { offset, item in
      let child = LabItemRow()
      graph.context.insert(child)
      child.position = offset
      try child.write(item, codec.child("items", offset), graph)
      return child
    }
    lookup = try codec.lookup(record)
  }

  func read(_ codec: FieldCodec) throws -> LabReport {
    let record = LabReport(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      collectionDate: try codec.decode(valueCollectionDate, "collectionDate"),
      collectionTime: try codec.decode(valueCollectionTime, "collectionTime"),
      reportDate: try codec.decode(valueReportDate, "reportDate"),
      reportTime: try codec.decode(valueReportTime, "reportTime"),
      specimen: try codec.decode(valueSpecimen, "specimen"),
      sourceKind: try codec.decode(valueSourceKind, "sourceKind"),
      otherSource: try codec.decode(valueOtherSource, "otherSource"),
      location: try codec.decode(valueLocation, "location"),
      assayMethod: try codec.decode(valueAssayMethod, "assayMethod"),
      sourceText: try codec.decode(valueSourceText, "sourceText"),
      sourceApp: try codec.decode(valueSourceApp, "sourceApp"),
      externalId: try codec.decode(valueExternalId, "externalId"),
      laboratory: try codec.decode(valueLaboratory, "laboratory"),
      notes: try codec.decode(valueNotes, "notes"),
      items: try items.sorted { $0.position < $1.position }.map {
        try $0.read(codec.child("items", $0.position))
      }
    )
    guard try lookup == codec.lookup(record) else { throw HRTError.invalidDocument }
    return record
  }
}
