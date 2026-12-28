import Foundation

public enum StockAction: String, Codable, CaseIterable, Sendable {
  case receipt = "Receipt"
  case use = "Use"
  case loss = "Loss"
  case recount = "Recount"
}
