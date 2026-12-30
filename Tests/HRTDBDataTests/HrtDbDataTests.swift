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
      let milestone = try #require(value.milestones.first)
      #expect(value.milestones.count == 1)
      #expect(milestone.profileId == value.profiles.first?.id)
      #expect(milestone.name == "Name change")
      #expect(milestone.date == (try LocalDate("2030-02-03")))
      #expect(milestone.notes == "Sample milestone")
      #expect(value.labMarkers.count == 29)
      let settings = try #require(value.estimationPreferences.first?.settings)
      #expect(settings.first { $0.name == "Enabled" }?.booleanValue == false)
      #expect(settings.first { $0.name == "Mode" }?.textValue == "Test")
      #expect(settings.first { $0.name == "Scale" }?.decimalValue == 1.25)
      #expect(value.medicationLogs.first?.snapshot?.ingredients.first?.compoundMassMg == 2)
      #expect(value.attachments.first?.content == Data([1, 2, 3]))
      #expect(
        try HrtDbData.decode(HrtDbData.export(value, format: format), format: format) == value)
    }
  }
}

extension HrtDbDataTests {
  @Test(arguments: DataFormat.allCases) func emptyAndVersion(_ format: DataFormat) throws {
    let v = GeneralVersion(
      type: .preview, tag: "中文", hash: "a", build: "42", comment: "hello\nworld")
    let snapshot = DataSnapshot(generalVersion: v)
    let data = try HrtDbData.export(snapshot, format: format)
    #expect(try !HrtDbData.isEncrypted(data, format: format))
    let metadata = try HrtDbData.readVersion(data, format: format)
    #expect(
      metadata.tag == v.tag && metadata.type == v.type && metadata.comment == v.comment
        && metadata.build == v.build && metadata.hash == v.hash)
    #expect(try HrtDbData.decode(data, format: format) == snapshot)
    #expect(throws: (any Error).self) {
      try HrtDbData.decode(data, format: format, credentials: .password("test"))
    }
  }
  @Test(arguments: DataFormat.allCases) func standalone(_ format: DataFormat) throws {
    let values = [
      "0.0000000000000000000000000001", "79228162514264337593543950335",
      "-1.0123456789012345678901234567",
    ]
    for text in values {
      let v = try #require(Decimal(string: text))
      let item = GeneralMeasurementRecord(
        profileId: UUID(), date: try LocalDate("2026-12-01"),
        time: try LocalTime("00:00:01.1234567"), type: .other, value: v, unit: .percentage,
        notes: "中 # ': \" \n")
      let bytes = try HrtDbSerialization.encode(item, format: format)
      #expect(
        try HrtDbSerialization.decode(GeneralMeasurementRecord.self, from: bytes, format: format)
          == item)
    }
  }
  @Test func strict() throws {
    let data = try HrtDbData.export(DataSnapshot())
    let json = String(decoding: data, as: UTF8.self)
    for bad in ["{\"Unknown\":true,", "{\"Profiles\":[],", "{\"Profiles\":null,"] {
      #expect(throws: (any Error).self) {
        try HrtDbData.decode(Data((bad + json.dropFirst()).utf8))
      }
    }
    for token in ["1", "0.0", "\"0\"", "false", "null", "2147483648"] {
      let changed = json.replacingOccurrences(of: "\"Major\":0", with: "\"Major\":" + token)
      #expect(throws: (any Error).self) { try HrtDbData.decode(Data(changed.utf8)) }
    }
    #expect(throws: (any Error).self) { try HrtDbData.decode(Data([239, 187, 191]) + data) }
    #expect(throws: (any Error).self) { try HrtDbData.decode(data + data) }
    #expect(throws: HRTError.unsupportedVersion) {
      try HrtDbData.export(.init(generalVersion: .init(patch: 1)))
    }
  }
  @Test func bsonFraming() throws {
    let data = try HrtDbData.export(DataSnapshot(), format: .bson)
    for n in 0..<data.count {
      #expect(throws: (any Error).self) { try HrtDbData.decode(data.prefix(n), format: .bson) }
    }
    #expect(throws: HRTError.invalidDocument) {
      try HrtDbData.decode(data + Data([0]), format: .bson)
    }
  }
  @Test func yamlSyntax() throws {
    let yaml = String(decoding: try HrtDbData.export(DataSnapshot(), format: .yaml), as: UTF8.self)
    for bad in ["Unknown", "!!str 'Unknown'", "&tag 'Unknown'", "*tag"] {
      let changed = yaml.replacingOccurrences(of: "\"Unknown\"", with: bad)
      #expect(throws: (any Error).self) { try HrtDbData.decode(Data(changed.utf8), format: .yaml) }
    }
    #expect(throws: (any Error).self) {
      try HrtDbData.decode(Data((yaml + "---\n" + yaml).utf8), format: .yaml)
    }
  }
  @Test(arguments: DataFormat.allCases) func direct(_ format: DataFormat) throws {
    let profile = Profile()
    var row = MedicationLog(profileId: profile.id, date: try LocalDate("2026-07-08"), route: .oral)
    try row.captureDirectDose([.init(name: "E2", code: "E2", massMg: 1)])
    let s = DataSnapshot(profiles: [profile], medicationLogs: [row])
    #expect(try HrtDbData.decode(HrtDbData.export(s, format: format), format: format) == s)
  }
  @Test(arguments: DataFormat.allCases) func profileMeasurements(_ format: DataFormat) throws {
    let profile = Profile(
      height: 170.5, heightUnit: .centimeter, weight: 140.25, weightUnit: .pound)
    let snapshot = DataSnapshot(profiles: [profile])
    let bytes = try HrtDbData.export(snapshot, format: format)
    #expect(try HrtDbData.decode(bytes, format: format) == snapshot)
  }

  @Test func encryptedFile() throws {
    let url = URL.temporaryDirectory.appending(path: UUID().uuidString + ".yml")
    defer { try? FileManager.default.removeItem(at: url) }
    let value = DataSnapshot(profiles: [Profile(displayName: "E")])
    let c = DataEncryptionCredentials.password("temporary-test-only")
    try HrtDbData.write(value, to: url, credentials: c)
    #expect(try HrtDbData.read(from: url, credentials: c) == value)
    #expect(throws: (any Error).self) { try HrtDbData.read(from: url) }
    #expect(throws: (any Error).self) {
      try HrtDbData.read(from: url, credentials: .password("wrong"))
    }
  }
}
