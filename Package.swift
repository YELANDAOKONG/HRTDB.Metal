// swift-tools-version: 6.3
import PackageDescription

let components = [
  "HRTDBDomain", "HRTDBCatalog", "HRTDBCryptography", "HRTDBData", "HRTDBEntities",
  "HRTDBEstimation", "HRTDBEntitiesEncryption",
]
let libraries = components + ["HRTDB"]
let package = Package(
  name: "HRTDB",
  platforms: [
    .macOS(.v26), .iOS(.v26), .macCatalyst(.v26), .watchOS(.v26), .tvOS(.v26), .visionOS(.v26),
  ],
  products: libraries.map { .library(name: $0, targets: [$0]) },
  targets: [
    .target(name: "CHRTCrypto", cxxSettings: [.define("Botan", to: "HRTDBBotan")]),
    .target(name: "HRTDBDomain", resources: [.process("Resources")]),
    .target(
      name: "HRTDBCatalog", dependencies: ["HRTDBDomain"], resources: [.process("Resources")]),
    .target(name: "HRTDBCryptography", dependencies: ["CHRTCrypto"]),
    .target(
      name: "HRTDBData", dependencies: ["HRTDBDomain", "HRTDBCryptography"],
      resources: [.process("Resources")]),
    .target(
      name: "HRTDBEntities", dependencies: ["HRTDBDomain", "HRTDBData"]),
    .target(
      name: "HRTDBEstimation", dependencies: ["HRTDBDomain"], resources: [.process("Resources")]),
    .target(
      name: "HRTDBEntitiesEncryption",
      dependencies: ["HRTDBEntities", "HRTDBDomain", "HRTDBData", "HRTDBCryptography"]),
    .testTarget(
      name: "HRTDBEntitiesEncryptionTests",
      dependencies: ["HRTDBEntitiesEncryption", "HRTDBEntities", "HRTDBDomain", "HRTDBData", "HRTDBCryptography"]),
    .target(name: "HRTDB", dependencies: components.map { .byName(name: $0) }),
    .testTarget(name: "HRTDBTests", dependencies: ["HRTDB"]),
    .testTarget(name: "HRTDBDomainTests", dependencies: ["HRTDBDomain"]),
    .testTarget(name: "HRTDBCatalogTests", dependencies: ["HRTDBCatalog", "HRTDBDomain"]),
    .testTarget(
      name: "HRTDBCryptographyTests", dependencies: ["HRTDBCryptography"],
      resources: [.process("Fixtures")]),
    .testTarget(
      name: "HRTDBDataTests", dependencies: ["HRTDBData", "HRTDBDomain", "HRTDBCryptography"],
      resources: [.process("Fixtures")]),
    .testTarget(
      name: "HRTDBEntitiesTests", dependencies: ["HRTDBEntities", "HRTDBDomain", "HRTDBData"]),
    .testTarget(
      name: "HRTDBEstimationTests", dependencies: ["HRTDBEstimation", "HRTDBDomain"],
      resources: [.process("Fixtures")]),
  ], cxxLanguageStandard: .cxx20)
