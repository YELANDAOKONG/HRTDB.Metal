import Foundation

public struct GeneralVersion: Codable, Sendable, Equatable {
  public var major: Int32
  public var minor: Int32
  public var patch: Int32
  public var revision: Int32
  public var type: VersionType
  public var tag: String?
  public var hash: String?
  public var build: String?
  public var comment: String?

  public init(
    major: Int32 = 0,
    minor: Int32 = 0,
    patch: Int32 = 0,
    revision: Int32 = 0,
    type: VersionType = .unknown,
    tag: String? = nil,
    hash: String? = nil,
    build: String? = nil,
    comment: String? = nil
  ) {
    self.major = major
    self.minor = minor
    self.patch = patch
    self.revision = revision
    self.type = type
    self.tag = tag
    self.hash = hash
    self.build = build
    self.comment = comment
  }

  enum CodingKeys: String, CodingKey {
    case major = "Major"
    case minor = "Minor"
    case patch = "Patch"
    case revision = "Revision"
    case type = "Type"
    case tag = "Tag"
    case hash = "Hash"
    case build = "Build"
    case comment = "Comment"
  }
}
extension GeneralVersion: Comparable, Hashable {
  public func hash(into hasher: inout Hasher) { hasher.combine(components) }
  public func validate() throws {
    guard components.allSatisfy({ $0 >= 0 }), (tag?.utf16.count ?? 0) <= 64,
      (hash?.utf16.count ?? 0) <= 256, (build?.utf16.count ?? 0) <= 128,
      (comment?.utf16.count ?? 0) <= 1024
    else { throw HRTError.unsupportedVersion }
  }
  private var components: [Int32] { [major, minor, patch, revision] }
  public static func == (a: Self, b: Self) -> Bool { a.components == b.components }
  public static func < (a: Self, b: Self) -> Bool {
    a.components.lexicographicallyPrecedes(b.components)
  }
  public enum Component: Int, Sendable { case major, minor, patch, revision }
  public func incrementing(_ component: Component) throws -> Self {
    try validate()
    var v = self
    var c = components
    let i = component.rawValue
    guard c[i] < .max else { throw HRTError.unsupportedVersion }
    c[i] += 1
    for j in (i + 1)..<4 { c[j] = 0 }
    (v.major, v.minor, v.patch, v.revision) = (c[0], c[1], c[2], c[3])
    return v
  }
}
