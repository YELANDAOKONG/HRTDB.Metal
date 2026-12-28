import Foundation

public enum MedicationEventType: String, Codable, CaseIterable, Sendable {
  case administration = "Administration"
  case patchApplied = "PatchApplied"
  case patchRemoved = "PatchRemoved"
  case implantInserted = "ImplantInserted"
  case implantRemoved = "ImplantRemoved"
}
