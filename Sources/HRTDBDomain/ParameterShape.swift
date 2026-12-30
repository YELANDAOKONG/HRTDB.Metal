public enum ParameterShape: String, Codable, Sendable, CaseIterable {
  case scalar = "Scalar"
  case vector = "Vector"
  case matrix = "Matrix"
}
