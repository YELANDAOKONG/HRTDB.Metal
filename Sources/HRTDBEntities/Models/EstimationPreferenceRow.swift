import Foundation
import HRTDBDomain
import SwiftData

@Model final class EstimationPreferenceRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueTargetId: Data = Data()
  var valueAlgorithmId: Data = Data()
  var valueParameterSetId: Data = Data()
  var personalPkModelLink: PersonalPkModelRow?
  var markerLink: LabMarkerRow?
  var valueCalibrationMethodId: Data = Data()
  var valueSettings: Data = Data()

  init(key: UUID) { self.key = key }

  func write(_ record: EstimationPreference, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueTargetId = try codec.encode(record.targetId, "targetId")
    valueAlgorithmId = try codec.encode(record.algorithmId, "algorithmId")
    valueParameterSetId = try codec.encode(record.parameterSetId, "parameterSetId")
    personalPkModelLink = try graph.find(PersonalPkModelRow.self, record.personalPkModelId)
    markerLink = try graph.find(LabMarkerRow.self, record.markerId)
    valueCalibrationMethodId = try codec.encode(record.calibrationMethodId, "calibrationMethodId")
    valueSettings = try codec.encode(record.settings, "settings")
  }

  func read(_ codec: FieldCodec) throws -> EstimationPreference {
    let record = EstimationPreference(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      targetId: try codec.decode(valueTargetId, "targetId"),
      algorithmId: try codec.decode(valueAlgorithmId, "algorithmId"),
      parameterSetId: try codec.decode(valueParameterSetId, "parameterSetId"),
      personalPkModelId: personalPkModelLink?.key,
      markerId: markerLink?.key,
      calibrationMethodId: try codec.decode(valueCalibrationMethodId, "calibrationMethodId"),
      settings: try codec.decode(valueSettings, "settings")
    )
    return record
  }
}
