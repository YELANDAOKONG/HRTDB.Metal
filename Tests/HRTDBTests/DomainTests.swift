import CryptoKit
import Foundation
import HRTDB
import Testing

func sample() throws -> DataSnapshot {
  let profile = Profile(displayName: "示例")
  let drug = try #require(BuiltInMedicationCatalog.find("progynova-1-mg")).createMedication(
    profileId: profile.id)
  var data = DataSnapshot(
    profiles: [profile], medications: [drug], labMarkers: BuiltInLabMarkers.entries)
  let row = MedicationLog(
    profileId: profile.id, medicationId: drug.id, date: try LocalDate("2024-02-29"),
    time: try LocalTime("12:34:56.0000001"), dose: 2, doseUnit: .tablet, route: .oral)
  try data.save(row)
  data.attachments = [
    Attachment(
      medicationId: drug.id, fileName: "a", contentType: "text/plain", content: Data([1, 2, 3]))
  ]
  return data
}
@Test func catalog() throws {
  #expect(BuiltInMedicationCatalog.entries.count == 117)
  #expect(MedicationCatalog.entries.count == 44)
  #expect(BuiltInLabMarkers.entries.count == 29)
  #expect(ParameterCatalog.availableSets.count == 6)
  #expect(!BuiltInMedicationCatalog.search("补佳乐").isEmpty)
  for item in BuiltInMedicationCatalog.entries { try item.formulation.validate() }
}
@Test(arguments: DataFormat.allCases) func roundTrip(_ format: DataFormat) throws {
  let value = try sample()
  let bytes = try HrtDbData.export(value, format: format)
  if let folder = ProcessInfo.processInfo.environment["HRTDB_TEST_OUTPUT"] {
    let path = URL(filePath: folder).appending(path: "sample.\(format)")
    try bytes.write(to: path)
    if let original = try? Data(contentsOf: path.appendingPathExtension("net")) {
      let other = try HrtDbData.decode(original, format: format)
      #expect(
        other.medicationLogs.first?.snapshot?.ingredients
          == value.medicationLogs.first?.snapshot?.ingredients)
    }
  }
  #expect(try HrtDbData.decode(bytes, format: format) == value)
  #expect(throws: (any Error).self) { try HrtDbData.decode(bytes.dropLast(), format: format) }
}
@Test func timestamp() throws {
  #expect(
    try Instant("2024-03-01T00:00:00.1234567+08:00").description == "2024-02-29T16:00:00.1234567Z")
  #expect(try Instant("0001-01-01T00:00:00Z").ticks == 0)
  #expect(throws: HRTError.invalidTime) { try LocalDate("1900-02-29") }
}
@Test func editing() throws {
  var db = try sample()
  db.medications[0].compoundInfo?.ingredients[0].strength = 5
  var log = db.medicationLogs[0]
  log.dose = 3
  try db.save(log)
  #expect(db.medicationLogs[0].snapshot?.ingredients.first?.compoundMassMg == 3)
  db.medications[0].profileId = UUID()
  #expect(throws: HRTError.invalidReference) { try db.validate() }
}
@Test func inventory() throws {
  var lot = InventoryLot(profileId: UUID(), medicationId: UUID(), unit: .tablet)
  let receipt = StockEntry(action: .receipt, quantity: 5)
  try lot.record(receipt)
  try lot.record(receipt)
  #expect(throws: HRTError.invalidStock) { try lot.record(.init(action: .use, quantity: 6)) }
  #expect(try lot.remaining == 5)
}

private let vector = Data(0..<128)
private var folder: URL? {
  ProcessInfo.processInfo.environment["HRTDB_TEST_OUTPUT"].map { URL(filePath: $0) }
}
@Test(arguments: DataFormat.allCases) func envelope(_ format: DataFormat) throws {
  let credentials = DataEncryptionCredentials.key(SymmetricKey(data: vector.prefix(32)))
  let data = try sample()
  let encrypted = try HrtDbData.export(data, format: format, credentials: credentials)
  #expect(try HrtDbData.isEncrypted(encrypted, format: format))
  #expect(try HrtDbData.decode(encrypted, format: format, credentials: credentials) == data)
  #expect(throws: (any Error).self) {
    try HrtDbData.decode(encrypted, format: format, credentials: .key(.init(size: .bits256)))
  }
  if let folder {
    let url = folder.appending(path: "sample.\(format)")
    try encrypted.write(to: url.appendingPathExtension("swenc"))
    let other = try Data(contentsOf: url.appendingPathExtension("enc"))
    #expect(
      try HrtDbData.decode(other, format: format, credentials: credentials).profiles.count == 1)
  }
}
