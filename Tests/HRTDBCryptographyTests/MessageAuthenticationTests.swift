import CryptoKit
import Foundation
import Testing

import HRTDBCryptography

struct MessageAuthenticationTests {
  @Test func rfc4231CaseOne() {
    let key = SymmetricKey(data: Data(repeating: 0x0b, count: 20))
    let message = Data("Hi There".utf8)
    let tag = MessageAuthentication.computeTag(message, key: key)
    let expected =
      "87aa7cdea5ef619d4ff0b4241a1d6cb02379f4e2ce4ec2787ad0b30545e17cde"
      + "daa833b7d6b8a702038b274eaea3f4e4be9d914eeb61f1702e696c203a126854"
    #expect(tag.map { String(format: "%02x", $0) }.joined() == expected)
    #expect(MessageAuthentication.verify(message, key: key, tag: tag))
  }

  @Test(arguments: [0, 131])
  func emptyMessage(_ keyLength: Int) throws {
    let key = SymmetricKey(data: Data((0..<keyLength).map { UInt8($0) }))
    var output = Data(repeating: 42, count: 66).dropFirst()
    try MessageAuthentication.computeTag(Data(), key: key, output: &output)
    let tag = MessageAuthentication.computeTag(Data(), key: key)
    #expect(tag.count == 64)
    #expect(output == tag + Data([42]))
    #expect(MessageAuthentication.verify(Data(), key: key, tag: tag))
  }

  @Test func shortOutput() {
    let key = SymmetricKey(size: .bits256)
    var output = Data(count: MessageAuthentication.tagLength - 1)
    #expect(throws: ProtectionError.invalidLength) {
      try MessageAuthentication.computeTag(Data(), key: key, output: &output)
    }
  }

  @Test func rejectsMismatches() {
    let message = Data("message".utf8)
    let key = SymmetricKey(size: .bits256)
    var tag = MessageAuthentication.computeTag(message, key: key)
    #expect(!MessageAuthentication.verify(message, key: .init(size: .bits256), tag: tag))
    #expect(!MessageAuthentication.verify(Data(), key: key, tag: tag))
    #expect(!MessageAuthentication.verify(message, key: key, tag: tag.dropLast()))
    #expect(!MessageAuthentication.verify(message, key: key, tag: tag + Data([0])))
    tag[tag.startIndex] ^= 1
    #expect(!MessageAuthentication.verify(message, key: key, tag: tag))
  }
}
