public enum RecordSourceKind: String, Codable, Sendable, CaseIterable {
  case manual = "Manual"
  case documentExtraction = "DocumentExtraction"
  case device = "Device"
  case externalApplication = "ExternalApplication"
  case `import` = "Import"
  case other = "Other"
}
