import Foundation
import HRTDBDomain
import Testing

struct MeasurementUnitConverterTests {
  @Test(arguments: [Decimal(-1), 0, 2.54, 100]) func lengthAndMass(_ value: Decimal) {
    #expect(LengthUnit.inch.convert(value, to: .centimeter) == value * 2.54)
    #expect(LengthUnit.centimeter.convert(value * 2.54, to: .inch) == value)
    #expect(
      MassUnit.kilogram.convert(value, to: .pound) == value * Decimal(string: "2.20462262184878")!)
    #expect(
      MassUnit.pound.convert(value * Decimal(string: "2.20462262184878")!, to: .kilogram) == value)
  }
}
struct GeneralMeasurementUnitConverterTests {
  @Test(arguments: GeneralMeasurementUnit.allCases, GeneralMeasurementUnit.allCases)
  func compatible(_ source: GeneralMeasurementUnit, _ target: GeneralMeasurementUnit) throws {
    let groups: [[GeneralMeasurementUnit]] = [
      [.mmhg, .kPa], [.celsius, .fahrenheit], [.mgPerDl, .mmolPerL],
    ]
    let valid = source == target || groups.contains { $0.contains(source) && $0.contains(target) }
    #expect(source.canConvert(to: target) == valid)
    if valid {
      let output = try source.convert(37, to: target)
      #expect(try abs(target.convert(output, to: source) - 37) < 0.00000000001)
    } else {
      #expect(throws: HRTError.incompatibleUnits) { try source.convert(37, to: target) }
    }
  }
  @Test func anchors() throws {
    #expect(try GeneralMeasurementUnit.celsius.convert(37, to: .fahrenheit) == 98.6)
    #expect(try GeneralMeasurementUnit.mmhg.convert(760, to: .kPa) == 101.325)
    #expect(try GeneralMeasurementUnit.mmolPerL.convert(5, to: .mgPerDl) == 90.078)
  }
}
struct LabUnitConverterTests {
  @Test(arguments: LabUnit.allCases, LabUnit.allCases)
  func pairs(_ source: LabUnit, _ target: LabUnit) throws {
    let scales: [[LabUnit: Decimal]] = [
      [
        .gPerDl: Decimal(Int64(10_000_000_000_000)), .gPerL: Decimal(Int64(1_000_000_000_000)),
        .mgPerDl: Decimal(Int64(10_000_000_000)),
        .ugPerMl: 1_000_000_000, .ugPerDl: 10_000_000, .ugPerL: 1_000_000, .ngPerMl: 1_000_000,
        .ngPerDl: 10000, .ngPerL: 1000, .pgPerMl: 1000, .pgPerDl: 10, .pgPerL: 1,
      ],
      [
        .mmolPerL: 1_000_000_000, .nmolPerMl: 1_000_000, .nmolPerDl: 10000, .nmolPerL: 1000,
        .pmolPerDl: 10, .pmolPerL: 1,
      ],
      [.iuPerMl: 1_000_000, .miuPerMl: 1000, .iuPerL: 1000, .miuPerL: 1, .microIuPerMl: 1],
    ]
    if source == target {
      #expect(try source.convert(-2, to: target, molecularWeight: 0) == (-2))
    } else if let group = scales.first(where: { $0[source] != nil && $0[target] != nil }) {
      #expect(source.canConvertDirectly(to: target))
      #expect(try source.convert(2, to: target) == 2 * group[source]! / group[target]!)
    } else {
      #expect(!source.canConvertDirectly(to: target))
      #expect(throws: HRTError.incompatibleUnits) { try source.convert(2, to: target) }
    }
  }
  @Test func molecular() throws {
    #expect(
      try LabUnit.pgPerMl.convert(
        272.38, to: .pmolPerL, molecularWeight: MolecularWeights.estradiol) == 1000)
    #expect(
      try LabUnit.nmolPerL.convert(1, to: .ngPerDl, molecularWeight: MolecularWeights.testosterone)
        == 28.842)
    #expect(try LabUnit.mgPerDl.convert(90.078, to: .mmolPerL, molecularWeight: 180.156) == 5)
    #expect(throws: HRTError.incompatibleUnits) {
      try LabUnit.pgPerMl.convert(1, to: .pmolPerL, molecularWeight: 0)
    }
    #expect(throws: HRTError.incompatibleUnits) {
      try LabUnit.ngPerMl.convert(1, to: .iuPerL, molecularWeight: 40)
    }
  }
  @Test func activity() throws {
    #expect(
      try LabUnit.ngPerMl.convert(1, to: .miuPerL, iuPerGram: ClinicalIUFactors.prolactin) == 21.2)
    #expect(try LabUnit.miuPerL.convert(21.2, to: .ngPerMl, iuPerGram: 21200) == 1)
    #expect(try LabUnit.mgPerDl.convert(1.25, to: .iuPerMl, iuPerGram: 2000) == 0.025)
    #expect(throws: HRTError.incompatibleUnits) {
      try LabUnit.ngPerL.convert(1, to: .iuPerL, iuPerGram: -1)
    }
    #expect(throws: HRTError.incompatibleUnits) {
      try LabUnit.nmolPerL.convert(1, to: .iuPerL, iuPerGram: 4)
    }
  }
}
struct MedicationDoseConverterTests {
  @Test(arguments: [
    "E1", "E2", "E3", "P4", "T", "EB", "EV", "EC", "EN", "EEN", "EU", "TC", "TE", "TU",
  ]) func factors(_ code: String) throws {
    let mass = try #require(HormoneMass.find(" \(code.lowercased())\t"))
    #expect(try mass.parentMassMg(mass.molecularWeight) == mass.parentMolecularWeight)
    #expect(throws: HRTError.invalidDose) { try mass.parentMassMg(-1) }
  }
  @Test func aliases() {
    #expect(HormoneMass.find("EEn") == HormoneMass.find("EN"))
    #expect(HormoneMass.find("Estradiol") == nil)
    #expect(HormoneMass.find(nil) == nil)
    #expect(MedicationCatalog.find("Norethindrone")?.code == "NET")
  }
}
