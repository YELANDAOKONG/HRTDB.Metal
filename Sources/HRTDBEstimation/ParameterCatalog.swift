import Foundation
import HRTDBDomain

public enum ParameterCatalog {
  public static let availableSets: [ParameterSet] = resource("Parameters", bundle: .module)
}
