import Foundation

public enum VersionType: String, Codable, CaseIterable, Sendable {
  case unknown = "Unknown"
  case release = "Release"
  case stable = "Stable"
  case preview = "Preview"
  case beta = "Beta"
  case alpha = "Alpha"
  case canary = "Canary"
  case nightly = "Nightly"
  case dev = "Dev"
  case debug = "Debug"
  case local = "Local"
}
