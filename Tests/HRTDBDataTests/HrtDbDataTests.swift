import CryptoKit
import Foundation
import HRTDBData
import HRTDBDomain
import Testing

struct HrtDbDataTests {
  @Test(arguments: DataFormat.allCases) func dotNetFixtures(_ format: DataFormat) throws {
    func file(_ ext: String) throws -> Data {
      try Data(
        contentsOf: #require(Bundle.module.url(forResource: "sample.\(format)", withExtension: ext))
      )
    }
    let clear = try HrtDbData.decode(file("net"), format: format)
    let encrypted = try HrtDbData.decode(
      file("enc"), format: format, credentials: .key(SymmetricKey(data: Data(0..<32))))
    for value in [clear, encrypted] {
      #expect(value.profiles.first?.displayName == "示例")
      #expect(value.labMarkers.count == 29)
      #expect(value.medicationLogs.first?.snapshot?.ingredients.first?.compoundMassMg == 2)
      #expect(value.attachments.first?.content == Data([1, 2, 3]))
      #expect(
        try HrtDbData.decode(HrtDbData.export(value, format: format), format: format) == value)
    }
  }
}
