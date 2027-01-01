import Foundation
import HRTDBDomain
import SwiftData

public struct AttachmentMetadata: Codable, Sendable, Equatable, Identifiable {
  public let id: UUID
  public let createdAt: Instant
  public let updatedAt: Instant
  public let archivedAt: Instant?
  public let labReportId: UUID?
  public let medicationId: UUID?
  public let medicalEventId: UUID?
  public let journalRecordId: UUID?
  public let fileName: String
  public let contentType: String
  public let byteCount: Int
}

@Model final class AttachmentBody {
  @Attribute(.externalStorage) var bytes: Data
  init(_ bytes: Data) { self.bytes = bytes }
}

extension StoreReader {
  func attachmentMetadata() throws -> [AttachmentMetadata] {
    let rows = try context.fetch(FetchDescriptor<AttachmentRow>())
    var found = [UUID: AttachmentRow]()
    for row in rows {
      guard found.updateValue(row, forKey: row.key) == nil else { throw HRTError.invalidDocument }
    }
    let entries = manifest.tables["Attachment"] ?? []
    guard entries.count == rows.count else { throw HRTError.invalidDocument }
    return try entries.map { entry in
      let row = try required(found.removeValue(forKey: entry.id))
      let codec = FieldCodec(protection: protection, address: "Attachment/" + entry.id.uuidString)
      let metadata = try row.metadata(codec)
      guard try Manifest.digest(metadata) == entry.metadataDigest else {
        throw HRTError.invalidDocument
      }
      return metadata
    }
  }
}
