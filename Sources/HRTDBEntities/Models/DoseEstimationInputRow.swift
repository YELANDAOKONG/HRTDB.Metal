import Foundation
import HRTDBDomain
import SwiftData

@Model final class DoseEstimationInputRow {
  var owner: MedicationLogRow?
  var position: Int = 0
  var valueAlgorithmId: Data = Data()
  var valueName: Data = Data()
  var storedValue: Data = Data()
  var valueUnit: Data = Data()

  init() {}

  func write(_ record: DoseEstimationInput, _ codec: FieldCodec, _ graph: WriteGraph) throws {
    valueAlgorithmId = try codec.encode(record.algorithmId, "algorithmId")
    valueName = try codec.encode(record.name, "name")
    storedValue = try codec.encode(record.value, "value")
    valueUnit = try codec.encode(record.unit, "unit")
  }

  func read(_ codec: FieldCodec) throws -> DoseEstimationInput {
    let record = DoseEstimationInput(
      algorithmId: try codec.decode(valueAlgorithmId, "algorithmId"),
      name: try codec.decode(valueName, "name"),
      value: try codec.decode(storedValue, "value"),
      unit: try codec.decode(valueUnit, "unit")
    )
    return record
  }
}
