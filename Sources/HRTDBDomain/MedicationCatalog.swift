import Foundation

package func resource<T: Decodable>(_ name: String, bundle: Bundle) -> T {
  do {
    guard let url = bundle.url(forResource: name, withExtension: "json") else {
      throw HRTError.invalidDocument
    }
    return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
  } catch { preconditionFailure("Invalid bundled HRTDB resource: \(name)") }
}
extension String {
  package var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
  package var normalized: String { trimmed.uppercased() }
}
extension Substance {
  public func createMedication(profileId: UUID) -> Medication {
    .init(
      profileId: profileId, genericName: name, substanceCode: code, category: category,
      commonRoutes: commonRoutes)
  }
}
public enum MedicationCatalog {
  public static let entries: [Substance] = resource("Substances", bundle: .module)
  public static func find(_ term: String) -> Substance? {
    let aliases = [
      "OESTRONE": "E1", "OESTRIOL": "E3", "PIPERAZINE ESTRONE SULFATE": "ESTROPIPATE",
      "PIPERAZINE ESTRONE SULPHATE": "ESTROPIPATE", "BICAL": "BICA", "RALOX": "RLX", "EEN": "EN",
      "LEUPROLIDE": "LEUP", "NORETHINDRONE": "NET", "MICRONIZED PROGESTERONE": "P4",
    ]
    let q = aliases[term.normalized] ?? term.normalized
    return entries.first { $0.code.normalized == q || $0.name.normalized == q }
  }
}
public enum BuiltInLabMarkers {
  public static let entries: [LabMarker] = resource("Markers", bundle: .module)
}
