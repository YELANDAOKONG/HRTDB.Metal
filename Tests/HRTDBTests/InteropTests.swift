#if os(macOS)
  import Foundation
  import Testing
  import HRTDB

  private let peer = ProcessInfo.processInfo.environment["HRTDB_PEER"]
  @Test(.enabled(if: peer != nil)) func liveDotNet() async throws {
    let task = Process()
    let input = Pipe()
    let output = Pipe()
    task.executableURL = URL(filePath: try #require(peer))
    task.standardInput = input
    task.standardOutput = output
    try task.run()
    defer {
      try? input.fileHandleForWriting.close()
      if task.isRunning { task.terminate() }
    }
    func send(_ data: Data) throws {
      try input.fileHandleForWriting.write(
        contentsOf: Data((data.base64EncodedString() + "\n").utf8))
    }
    var pending = Data()
    func receive() throws -> Data {
      while !pending.contains(10) {
        let chunk = output.fileHandleForReading.availableData
        guard !chunk.isEmpty else { throw HRTError.invalidDocument }
        pending.append(chunk)
      }
      let line = pending.prefix(while: { $0 != 10 })
      pending.removeFirst(line.count + 1)
      return try #require(Data(base64Encoded: line))
    }
    let domain = Data("test-domain".utf8)
    let message = Data("message".utf8)
    let recipient = try HybridExchange.PrivateKey()
    try send(recipient.publicKey.rawRepresentation)
    let shared = try await recipient.decapsulate(receive(), domain: domain)
    #expect(
      try LayeredEncryption.decrypt(receive(), key: shared, authenticating: domain) == message)
    let remote = try HybridExchange.PublicKey(rawRepresentation: receive())
    let (packet, key) = try remote.encapsulate(domain: domain)
    try send(packet)
    try send(LayeredEncryption.encrypt(message, key: key, authenticating: domain))
    let signer = try HybridSignature.PrivateKey()
    try send(signer.publicKey.rawRepresentation)
    try await send(signer.signature(for: message, domain: domain))
    let verifier = try HybridSignature.PublicKey(rawRepresentation: receive())
    #expect(try verifier.isValidSignature(receive(), for: message, domain: domain))
    var snapshot = try completeDataset()
    let profileId = try #require(snapshot.profiles.first?.id)
    let day = try LocalDate("2026-01-01")
    let startTime = try LocalTime("09:00:00.0000000")
    var nasal = MedicationLog(profileId: profileId, date: day, time: startTime, route: .intranasal)
    try nasal.captureDirectDose([.init(name: "Estradiol", code: "E2", massMg: 0.3)])
    var implant = MedicationLog(profileId: profileId, date: day, time: startTime, route: .implant)
    try implant.recordAdministration(
      .init(
        device: .init(name: "Estradiol", code: "E2", loadedMassMg: 50), quantity: 1,
        unit: .implant, route: .implant))
    implant.estimationInputs = [
      .init(algorithmId: "DualDepot", name: "ImplantReleaseHours", value: 24, unit: "h")
    ]
    let removal = try MedicationLog(
      profileId: profileId, date: day, time: LocalTime("21:00:00.0000000"),
      eventType: .implantRemoved,
      startEventId: implant.id, route: .implant)
    snapshot.medicationLogs += [nasal, implant, removal]
    let password = DataEncryptionCredentials.password("test-only-密码")
    for format in [DataFormat.json, .yaml, .bson] {
      try send(HrtDbData.export(snapshot, format: format, credentials: password))
      #expect(try HrtDbData.decode(receive(), format: format, credentials: password) == snapshot)
    }
    task.waitUntilExit()
    #expect(task.terminationStatus == 0)
  }
#endif
