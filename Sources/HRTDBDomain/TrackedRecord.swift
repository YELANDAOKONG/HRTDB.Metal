import Foundation

public protocol TrackedRecord: Identifiable, Codable, Sendable, Equatable where ID == UUID {
  var id: UUID { get }
  var createdAt: Instant { get set }
  var updatedAt: Instant { get set }
  var archivedAt: Instant? { get set }
}
