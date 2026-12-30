import Foundation
import HRTDBDomain

extension HormoneEstimator {
  public static let engine: EstimationEngine<ConcentrationInput, EstimationResult> = {
    var algorithms = [String: EstimationEngine<ConcentrationInput, EstimationResult>.Algorithm]()
    for model in EstimationModel.allCases {
      algorithms[model.rawValue] = estimate
    }
    return .init(algorithms: algorithms)
  }()

  private static func estimate(
    _ preference: EstimationPreference, model: PersonalPkModel?, input: ConcentrationInput
  ) throws -> EstimationResult {
    guard let target = EstimationTarget(rawValue: preference.targetId),
      let algorithm = EstimationModel(rawValue: preference.algorithmId),
      let calibration = CalibrationMethod(rawValue: preference.calibrationMethodId),
      let set = ParameterCatalog.availableSets.first(where: {
        $0.info.id == preference.parameterSetId
      }),
      set.entries.contains(where: { $0.target == target })
    else { throw HRTError.invalidRequest }

    var request = EstimationRequest(
      profileId: preference.profileId, target: target, asOf: input.asOf,
      bodyWeightKg: input.bodyWeightKg, model: algorithm, calibration: calibration,
      labMarkerId: preference.markerId, parameterSetId: preference.parameterSetId)
    request.weightHistory = input.weightHistory
    request.limitOpenPatchWearToCutoff = input.limitOpenPatchWearToCutoff
    let unit = target == .estradiol ? "pg/mL" : target == .testosterone ? "ng/dL" : "ng/mL"
    for setting in preference.settings {
      switch setting.name {
      case "Baseline": request.baseline = try setting.number(unit)
      case "Shbg": request.shbgNmolPerL = try setting.number("nmol/L")
      case "Albumin": request.albuminGPerDl = try setting.number("g/dL")
      case "MaximumAmplitudeFold":
        request.calibrationOptions.maximumAmplitudeFold = try setting.number()
      case "MaximumAbsorptionFold":
        request.calibrationOptions.maximumAbsorptionFold = try setting.number()
      case "LogResidualScale": request.calibrationOptions.logResidualScale = try setting.number()
      case "MinimumDrugContribution":
        request.calibrationOptions.minimumDrugContribution = try setting.number(unit)
      case "SampleClusterHours":
        let hours = try setting.number("h")
        guard hours >= 1 / 36_000_000_000, hours * 36_000_000_000 < Double(Int64.max)
        else { throw HRTError.invalidRequest }
        request.calibrationOptions.sampleClusterHours = hours
      case "MinimumAbsorptionClusters":
        guard let count = Int32(exactly: try setting.number()),
          Decimal(count) == setting.decimalValue
        else { throw HRTError.invalidRequest }
        request.calibrationOptions.minimumAbsorptionClusters = Int(count)
      default: throw HRTError.invalidRequest
      }
    }
    for row in model?.routeAdjustments ?? [] where row.archivedAt == nil {
      var adjustment = RouteAdjustment(
        compoundCode: row.compoundCode, route: row.route, source: row.source)
      adjustment.medicationId = row.medicationId
      for setting in row.settings {
        switch setting.name {
        case "AbsorptionRateMultiplier": adjustment.absorptionRateMultiplier = try setting.number()
        case "HydrolysisRateMultiplier": adjustment.hydrolysisRateMultiplier = try setting.number()
        case "EliminationRateMultiplier":
          adjustment.eliminationRateMultiplier = try setting.number()
        case "ExposureMultiplier": adjustment.exposureMultiplier = try setting.number()
        case "GelPenetrationMultiplier": adjustment.gelPenetrationMultiplier = try setting.number()
        case "GelSurfaceLossMultiplier": adjustment.gelSurfaceLossMultiplier = try setting.number()
        case "FastFraction": adjustment.fastFraction = try setting.number()
        default: throw HRTError.invalidRequest
        }
      }
      request.routeAdjustments.append(adjustment)
    }
    return try run(request, medicationLogs: input.medicationLogs, labReports: input.labReports)
  }
}

extension EstimationSetting {
  fileprivate func number(_ expectedUnit: String = "1") throws -> Double {
    guard let decimalValue, unit == nil || unit == expectedUnit else {
      throw HRTError.invalidRequest
    }
    return NSDecimalNumber(decimal: decimalValue).doubleValue
  }
}
