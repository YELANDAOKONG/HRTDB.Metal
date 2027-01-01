import Foundation
import HRTDBDomain
import SwiftData

@Model final class MedicationPlanRow: EntityRow {
  @Attribute(.unique) var key: UUID
  var valueCreatedAt: Data = Data()
  var valueUpdatedAt: Data = Data()
  var valueArchivedAt: Data = Data()
  var profileLink: ProfileRow?
  var valueName: Data = Data()
  var valueStartsOn: Data = Data()
  var valueEndsOn: Data = Data()
  @Relationship(deleteRule: .cascade, inverse: \PlanDoseRow.owner) var doses: [PlanDoseRow] = []

  init(key: UUID) { self.key = key }

  func write(_ record: MedicationPlan, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueCreatedAt = try codec.encode(record.createdAt, "createdAt")
    valueUpdatedAt = try codec.encode(record.updatedAt, "updatedAt")
    valueArchivedAt = try codec.encode(record.archivedAt, "archivedAt")
    profileLink = try graph.find(ProfileRow.self, record.profileId)
    valueName = try codec.encode(record.name, "name")
    valueStartsOn = try codec.encode(record.startsOn, "startsOn")
    valueEndsOn = try codec.encode(record.endsOn, "endsOn")
    for old in doses { graph.context.delete(old) }
    doses = try record.doses.enumerated().map { offset, item in
      let child = PlanDoseRow()
      graph.context.insert(child)
      child.position = offset
      try child.write(item, codec.child("doses", offset), graph)
      return child
    }
  }

  func read(_ codec: FieldCodec) throws -> MedicationPlan {
    let record = MedicationPlan(
      id: key,
      createdAt: try codec.decode(valueCreatedAt, "createdAt"),
      updatedAt: try codec.decode(valueUpdatedAt, "updatedAt"),
      archivedAt: try codec.decode(valueArchivedAt, "archivedAt"),
      profileId: try required(profileLink?.key),
      name: try codec.decode(valueName, "name"),
      startsOn: try codec.decode(valueStartsOn, "startsOn"),
      endsOn: try codec.decode(valueEndsOn, "endsOn"),
      doses: try doses.sorted { $0.position < $1.position }.map {
        try $0.read(codec.child("doses", $0.position))
      }
    )
    return record
  }
}
