import Foundation
import HRTDBDomain
import SwiftData

@Model final class PersonalPkModelRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueTargetId: Data = Data()
  var valueAlgorithmId: Data = Data()
  var valueParameterSetId: Data = Data()
  var valueSeriesId: UUID?
  var valueModelName: Data = Data()
  var valueModelVersion: Data = Data()
  var valueRevision: Data = Data()
  var markerLink: LabMarkerRow?
  var valueFitMethod: Data = Data()
  var valueFittedAt: Data = Data()
  var valueNotes: Data = Data()
  @Relationship(deleteRule: .cascade, inverse: \PkRouteAdjustmentRow.owner) var routeAdjustments:
    [PkRouteAdjustmentRow] = []
  @Relationship(deleteRule: .cascade, inverse: \PkParameterRow.owner) var parameters:
    [PkParameterRow] = []
  @Relationship(deleteRule: .cascade, inverse: \PkObservationRow.owner) var observations:
    [PkObservationRow] = []

  init(key: UUID) { self.key = key }

  func write(_ record: PersonalPkModel, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueTargetId = try codec.encode(record.targetId, "targetId")
    valueAlgorithmId = try codec.encode(record.algorithmId, "algorithmId")
    valueParameterSetId = try codec.encode(record.parameterSetId, "parameterSetId")
    valueSeriesId = record.seriesId
    valueModelName = try codec.encode(record.modelName, "modelName")
    valueModelVersion = try codec.encode(record.modelVersion, "modelVersion")
    valueRevision = try codec.encode(record.revision, "revision")
    markerLink = try graph.find(LabMarkerRow.self, record.markerId)
    valueFitMethod = try codec.encode(record.fitMethod, "fitMethod")
    valueFittedAt = try codec.encode(record.fittedAt, "fittedAt")
    valueNotes = try codec.encode(record.notes, "notes")
    for old in routeAdjustments { graph.context.delete(old) }
    routeAdjustments = try record.routeAdjustments.enumerated().map { offset, item in
      let child = PkRouteAdjustmentRow()
      graph.context.insert(child)
      child.position = offset
      try child.write(item, codec.child("routeAdjustments", offset), graph)
      return child
    }
    for old in parameters { graph.context.delete(old) }
    parameters = try record.parameters.enumerated().map { offset, item in
      let child = PkParameterRow()
      graph.context.insert(child)
      child.position = offset
      try child.write(item, codec.child("parameters", offset), graph)
      return child
    }
    for old in observations { graph.context.delete(old) }
    observations = try record.observations.enumerated().map { offset, item in
      let child = PkObservationRow()
      graph.context.insert(child)
      child.position = offset
      try child.write(item, codec.child("observations", offset), graph)
      return child
    }
  }

  func read(_ codec: FieldCodec) throws -> PersonalPkModel {
    let record = PersonalPkModel(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      targetId: try codec.decode(valueTargetId, "targetId"),
      algorithmId: try codec.decode(valueAlgorithmId, "algorithmId"),
      parameterSetId: try codec.decode(valueParameterSetId, "parameterSetId"),
      seriesId: try required(valueSeriesId),
      modelName: try codec.decode(valueModelName, "modelName"),
      modelVersion: try codec.decode(valueModelVersion, "modelVersion"),
      revision: try codec.decode(valueRevision, "revision"),
      markerId: markerLink?.key,
      fitMethod: try codec.decode(valueFitMethod, "fitMethod"),
      fittedAt: try codec.decode(valueFittedAt, "fittedAt"),
      notes: try codec.decode(valueNotes, "notes"),
      routeAdjustments: try routeAdjustments.sorted { $0.position < $1.position }.map {
        try $0.read(codec.child("routeAdjustments", $0.position))
      },
      parameters: try parameters.sorted { $0.position < $1.position }.map {
        try $0.read(codec.child("parameters", $0.position))
      },
      observations: try observations.sorted { $0.position < $1.position }.map {
        try $0.read(codec.child("observations", $0.position))
      }
    )
    return record
  }
}
