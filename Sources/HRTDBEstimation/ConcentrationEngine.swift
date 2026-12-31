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
      case "History": request.calibrationOptions.history = try setting.choice()
      case "Routes": request.calibrationOptions.routes = try setting.choice()
      case "Fallback": request.calibrationOptions.fallback = try setting.choice()
      case "Parameters": request.calibrationOptions.parameters = try setting.choice()
      case "MaximumClearanceFold":
        request.calibrationOptions.maximumClearanceFold = try setting.number()
      case "MinimumClusters": request.calibrationOptions.minimumClusters = try setting.integer()
      case "IsolationFraction": request.calibrationOptions.isolationFraction = try setting.number()
      case "PriorLogSd": request.calibrationOptions.priorLogSd = try setting.number()
      case "CredibleMass": request.calibrationOptions.credibleMass = try setting.number()
      case "Mipd.Iterations": request.calibrationOptions.mipd.iterations = try setting.integer()
      case "HybridMipd.Iterations":
        request.calibrationOptions.hybridMipd.iterations = try setting.integer()
      case "HybridMipd.MemoryDays":
        request.calibrationOptions.hybridMipd.memoryDays = try setting.number()
      case "Ekf.ProcessSdPerDay":
        request.calibrationOptions.ekf.processSdPerDay = try setting.number()
      case "OuKalman.MemoryDays":
        request.calibrationOptions.ouKalman.memoryDays = try setting.number()
      case "FullBayes.Draws": request.calibrationOptions.fullBayes.draws = try setting.integer()
      case "FullBayes.Seed": request.calibrationOptions.fullBayes.seed = try setting.integer()
      case "FullBayes.DriftSdPerYear":
        request.calibrationOptions.fullBayes.driftSdPerYear = try setting.number()
      case "Mcmc.Draws": request.calibrationOptions.mcmc.draws = try setting.integer()
      case "Mcmc.Warmup": request.calibrationOptions.mcmc.warmup = try setting.integer()
      case "Mcmc.Seed": request.calibrationOptions.mcmc.seed = try setting.integer()
      case "Mcmc.ProposalSd": request.calibrationOptions.mcmc.proposalSd = try setting.number()
      case "Mcmc.MaxEvaluations":
        request.calibrationOptions.mcmc.maxEvaluations = try setting.integer()
      case "CpaInteraction.ApplyEstradiolAmplitudeToCpa":
        request.cpaInteraction.applyEstradiolAmplitudeToCpa = try setting.flag()
      case "CpaInteraction.ApplyCpaInhibitionToEstradiol":
        request.cpaInteraction.applyCpaInhibitionToEstradiol = try setting.flag()
      case "CpaInteraction.MaximumInhibition":
        request.cpaInteraction.maximumInhibition = try setting.number()
      case "CpaInteraction.HalfMaxNgPerMl":
        request.cpaInteraction.halfMaxNgPerMl = try setting.number("ng/mL")
      case "CpaInteraction.HillExponent": request.cpaInteraction.hillExponent = try setting.number()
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
  fileprivate func choice<T: RawRepresentable>() throws -> T where T.RawValue == String {
    guard unit == nil, let textValue, let value = T(rawValue: textValue) else {
      throw HRTError.invalidRequest
    }
    return value
  }
  fileprivate func integer() throws -> Int {
    guard let value = Int32(exactly: try number()), Decimal(value) == decimalValue else {
      throw HRTError.invalidRequest
    }
    return Int(value)
  }
  fileprivate func flag() throws -> Bool {
    guard unit == nil, let booleanValue else { throw HRTError.invalidRequest }
    return booleanValue
  }
  fileprivate func number(_ expectedUnit: String = "1") throws -> Double {
    guard let decimalValue, unit == nil || unit == expectedUnit else {
      throw HRTError.invalidRequest
    }
    return NSDecimalNumber(decimal: decimalValue).doubleValue
  }
}
