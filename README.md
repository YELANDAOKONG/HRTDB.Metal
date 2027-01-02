# HRTDB for Apple platforms

HRTDB is a Swift library for managing personal hormone replacement therapy (HRT) records in Apple apps. The port is based on commit `659449d` of the sibling HRTDB .NET repository.

The library requires Swift 6.3 or later and targets iOS, iPadOS, macOS, Mac Catalyst, watchOS, tvOS, and visionOS 26 or later. You can build the library, run it, and run the standard unit tests without .NET.

## Add HRTDB to your project

In Xcode, choose **File → Add Package Dependencies → Add Local** and select the directory containing [Package.swift](Package.swift). Each product has its own SwiftPM target, Xcode scheme, and test target.

For the full library, link `HRTDB` and use `import HRTDB`. You can also link individual products from the table below. Add `import HRTDBDomain` when using domain types directly.

| Product | Features | Direct dependencies |
| --- | --- | --- |
| HRTDBDomain | 22 record types with change tracking, UTC timestamps, ingredients, unit conversions, medication schedules, and inventory | Foundation |
| HRTDBCatalog | 117 medication presets, aliases, product label markets, and sources | HRTDBDomain |
| HRTDBCryptography | Key derivation, encryption, hybrid key exchange, and signatures | CryptoKit, internal CHRTCrypto target |
| HRTDBData | Snapshot validation, JSON, YAML, BSON, and encrypted files | HRTDBDomain, HRTDBCryptography |
| HRTDBEntities | SwiftData persistence, revision checks, and transactions | HRTDBDomain, HRTDBData |
| HRTDBEntitiesEncryption | Password or device-key protected SwiftData stores | HRTDBEntities, HRTDBDomain, HRTDBData, HRTDBCryptography |
| HRTDBEstimation | E2 and total testosterone estimation and calibration, derived free testosterone, oral CPA and BICA concentrations | HRTDBDomain |
| HRTDB | Re-exports all seven modules via `@_exported import` | All seven products above |

For a SwiftPM app, add these entries to the corresponding dependency lists in your package manifest.

```swift
// dependencies
.package(path: "../HRTDB.Metal")

// app target dependencies
.product(name: "HRTDB", package: "HRTDB.Metal")
```

## Save and read records

```swift
import Foundation
import HRTDB

func createExample() async throws -> DataSnapshot {
    let db = try HrtDbContext()
    let profile = Profile(displayName: "Example")
    let saved = try await db.transaction { data in
        data.profiles.append(profile)
        data.labMarkers = BuiltInLabMarkers.entries
        if let preset = BuiltInMedicationCatalog.find("progynova-1-mg") {
            data.medications.append(preset.createMedication(profileId: profile.id))
        }
    }
    return saved.snapshot
}
```

- `HrtDbContext()` creates an in-memory store. For encrypted storage use `EncryptedDatabase.open(url:credentials:)`. Use `try HrtDbContext(plaintextURL: fileURL)` only for intentionally unencrypted data.
- Share one actor instance per database. Call `try await db.read()` to get a snapshot and revision ID. Make edits inside `try await db.transaction(expecting: revision.id) { ... }`. When the closure returns, the context captures dose snapshots, updates tracking timestamps, and validates relationships. If it throws `HRTError.conflict`, read the latest revision before deciding how to merge changes.
- Both products share a SwiftData schema with 18 root models, ordered child relationships and separate attachment bodies. Root UUIDs are unique within each table. Snapshot transactions validate the full dataset, including business uniqueness constraints, and write changed roots with their owned children. Revision checks cover callers sharing the same actor. Apps with multiple writer processes must coordinate writes themselves.
- `LocalDate` stores a calendar date. `LocalTime` stores a UTC time of day with seven fractional digits. `Instant` preserves 100 ns precision. Pass `nil` for an unknown time. Converting to a Foundation `Date` via `Instant.date` may lose precision in the last digit.
- `MedicationCatalog` defines 44 ingredients. `BuiltInLabMarkers.entries` contains 29 lab markers. Each medication preset creates a new record. Product codes, inventory lot numbers, and record IDs are independent. Corrections to historical doses preserve the original formulation and conversion factors. Creating a lot leaves the stock level intact. Use `InventoryLot.record` to record inventory transactions.
- Call `snapshot.medications(profileId: id, containing: "EV")` for current products or `snapshot.medicationLogs(profileId: id, containing: "EV")` for captured doses. Both searches include archived records and run on the decrypted snapshot. Later product edits leave historical ingredient matches intact.

## Open an encrypted device database

```swift
import CryptoKit
import HRTDB

func loadRecords(url: URL, deviceKey: SymmetricKey) async throws -> DataSnapshot {
    let db = try await EncryptedDatabase.open(url: url, credentials: .key(deviceKey))
    do {
        let revision = try await db.read()
        await db.close()
        return revision.snapshot
    } catch {
        await db.close()
        throw error
    }
}
```

Use a random key of at least 256 bits retained by your app, for example in Keychain. For password access pass `.password(password)` with a nonempty string. The store uses a fresh 16-byte salt with HKDF-SHA512 for keys or Argon2id for UTF-8 passwords. The credential type is fixed at creation. Opening verifies the manifest, non-attachment records and attachment metadata. Attachment bodies are verified when read. Keep one actor per file for the session. Closing releases the derived keys and leaves snapshots already returned to callers intact.

The encryption product protects individual fields and the manifest with Twofish-XTS followed by AES-XTS in units of up to 1 MiB. HMAC-SHA512 binds each field to its root type, UUID and field path, including positions in owned collections. The encrypted manifest authenticates record digests, order and query projections. The format, credential type, salt, UUIDs, relationships, medication log dates, positions, sizes, counts and equality of indexed tokens within a scope are visible. Restoring an entire older database cannot be detected without external state. Use a fresh file for this schema. The new index table changes both plaintext and encrypted stores. The encrypted header remains v2. Earlier files require export and import using the General Data Protocol.

Both stores keep one unique token per indexed tuple in a separate table. Encrypted stores use scoped HMAC-SHA512 tokens. Plaintext stores use SHA-256 over the scope and tuple. The encrypted manifest binds each token to its root UUID. Full reads and opens recompute the tokens and check the entire table. Exact queries check the matching token against the manifest before fetching the root by UUID. They still decode the whole manifest. Swapping two values reassigns the tokens in the same save. Incomplete external references have no token. Archived preferences and route adjustments release their active keys. Index rows reveal the number of indexed tuples per root.

## Query and update individual records

Both database actors support these operations. The date range includes both endpoints and results follow snapshot order.

```swift
let revision = try await db.revisionID()
let logs = try await db.medicationLogs(profileId: profileId, from: start, through: end)
if let log = logs.first {
    _ = try await db.updateMedicationLogNotes(id: log.id, notes: notes, expecting: revision)
}
```

- The notes update checks the revision, updates the notes and timestamp, and commits the new manifest atomically. Use a snapshot transaction for edits that affect other records.
- Use `labMarker(profileId:code:)` with a nil profile for a built-in marker, or `symptomDefinition(profileId:name:)` for a profile's definition. The `medicationLog` and `labReport` lookups take `profileId`, `sourceApp` and `externalId`. Encrypted stores use keyed blind indexes for these exact matches.
- Use `activeEstimationPreference(profileId:targetId:)` for the current preference and `personalPkModel(seriesId:revision:)` for a specific model revision.
- Call `attachmentMetadata()` to list files and `attachment(id:)` to fetch one body. Selective queries authenticate the manifest and matching records. Full snapshot reads and transactions load all attachment contents.

## Schedule and record doses

A `DoseDefinition` describes one source. Choose a medication ID, ingredient amounts, a formulation with a quantity and unit, or one patch or implant with named contents. A device can have an unknown loaded mass. Link its removal to the application or insertion using `startEventId`.

Copy a template with `template.makePlanDose(planId:)`. Calendar doses use UTC time, a day interval and optional weekdays. For a fixed interval, set `recurrence = .fixedInterval`, an `anchorAt` instant and an interval of at least one minute. For example, `try TimeSpan("3.12:00:00")` represents 84 hours. Leave calendar fields at their defaults.

Use `plan.occurrences(on:)` to list a UTC day's scheduled doses. Calling `log.linkSchedule(occurrence)` preserves the original definition even for skipped or deferred doses. Once administration is confirmed, call `log.recordAdministration(actualDose, product: product)` to capture the actual dose. Omit the product for direct entries. You can also use `captureDirectDose` for standalone ingredients or formulations.

The three injection routes share `RouteCategory.injection`. Use `isSpecifiedInjection` to distinguish known intramuscular and subcutaneous routes from an unspecified injection. Preserve missing administration details as `nil`. Custom body regions, preparation forms, vehicles and topical products use distinct string ID types.

## Exchange data with .NET

SwiftData and EF Core use different SQLite schemas. Export a [General Data Protocol](Protocols/GeneralDataProtocol.md) file from .NET and import it into Swift. You can inspect the decoded snapshot before calling `replace`, which replaces the entire database and preserves the incoming record IDs, timestamps, and dose snapshots.

```swift
import Foundation
import CryptoKit
import HRTDB

func restore(from url: URL, key: SymmetricKey, into db: HrtDbContext) async throws {
    let revision = try await db.read()
    let data = try HrtDbData.read(from: url, credentials: .key(key))
    try await db.replace(with: data, expecting: revision.id)
}
```

- Use `HrtDbData.export` and `decode` for in-memory data. The `write` and `read` methods select the format by file extension. Supported extensions are `.json`, `.yaml`, `.yml`, and `.bson`. Omit `credentials` for plaintext files. For encrypted files, pass `.password(...)` or `.key(...)`. The authenticated data includes the format. Use `HrtDbSerialization` for individual protocol objects. It skips dataset-wide relationship checks.
- The current protocol version is `0.0.0.0`. Every `PkObservation` must include a `Decimal` field named `Residual`, even when its value is zero. The importer validates the field's presence and format, then recalculates it as `Observed - Predicted` using the values from the fit.
- The YAML reader and writer support the HRTDB subset, including indented mappings, sequences, and JSON-style scalars emitted by the .NET implementation. Quote string values. Tags, aliases, merge keys, multiple documents, and some multiline forms are unsupported.
- For exact decimal values, use `Decimal(string:)` with an explicit locale that defines the decimal separator. The protocol allows a 96-bit coefficient and up to 28 fractional digits. Swift may convert a `Decimal` literal through `Double` first.

## Estimate hormone concentrations

Pass an `EstimationRequest` containing the profile ID, body weight, UTC cutoff, model, and calibration method to `HormoneEstimator.run(_:medicationLogs:labReports:)`. Query the result at any instant with `result.at(instant)`. Available parameter sets include HRTDB, Recorder, Transmtf, Kira, Oyama, and Featherline. The estimator runs in memory and leaves the database untouched.

For E2 and total testosterone, set an explicit endogenous baseline to obtain a total concentration alongside the contribution from recorded doses. Incomplete history yields a `nil` total. Calibration requires an explicit baseline and the corresponding lab marker ID. Review the dose and lab diagnostics, planned wear flags, and evidence for absorption rates alongside the estimates.

Model 1.6.0 adds Kira's E2 and testosterone nasal and implant models to the `HRTDB` and `Kira` parameter sets. Nasal doses use the captured active-equivalent mass. Implants require a known, non-estimated load and default to constant release over 180 days for E2 or about 154 days for testosterone. A matching `DoseEstimationInput` named `ImplantReleaseHours` can override the duration (unit `h` or omitted). A valid linked removal known at `asOf` can shorten delivery without changing the rate. See [nasal and implant parameters](REFERENCES.md#nasal-and-implant-inputs).

Model 1.5.0 prioritizes the application’s release rate in µg/day, then the product snapshot’s rate. With neither rate, an exact load in mg enables first-order absorption (`.patchLoadUsed`). For a direct patch, supply `device: .init(name: "Estradiol", code: "E2", loadedMassMg: 0.72)`, `quantity: 1`, `unit: .patch` and `route: .transdermalPatch`. See [patch parameters](REFERENCES.md#patch-inputs).

In model 1.7.0, a valid linked removal known at `asOf` takes precedence over planned wear. With neither, the forecast assumes the patch stays on beyond `asOf`. `.patchWearOpen` flags that assumption and `wearHours` stays `nil`. To limit delivery to the cutoff, set `limitOpenPatchWearToCutoff` on `EstimationRequest` or `ConcentrationInput`. After `asOf` this option projects only previously delivered exposure, marks history incomplete and omits the total. It does not create a removal record or persist a setting. Recompute affected forecasts.

Model 1.4.0 applies the Kira estradiol volume correction at each prediction and calibration time. Only the Kira E2 model uses a 45 kg floor and a smooth transition to recorded weight at 48 kg.

Use `SublingualDetails.quick`, `.casual`, `.standard` or `.strict` for 2, 5, 10 or 15 minutes. Custom durations such as `SublingualDetails(durationMinutes: 7.5)` interpolate linearly between anchors and use endpoint fractions outside the range. Featherline defaults to 8%. Recompute affected estimates and fits when upgrading.

The estimator supports oral cyproterone acetate (CPA) and bicalutamide (BICA) in `HRTDB`, `Oyama`, `Transmtf` and `Kira`. The default `HRTDB` and `Oyama` scale BICA volume by body weight. `Transmtf` and `Kira` use a fixed 50.2 L volume, which can yield substantially higher estimates. See [model comparisons](REFERENCES.md#oral-antiandrogens) for the label data and limitations. Request each compound separately with `.cyproteroneAcetate` or `.bicalutamide`. Both use the recorded compound mass in mg and return ng/mL. Choose `.none` for calibration, omit the lab marker, and omit the baseline or set it to zero. With complete history, the total equals the modeled drug contribution. These curves estimate drug exposure independently of E2 and T. They do not predict testosterone suppression.

For total testosterone results, `try result.freeTestosterone(at: instant)` returns calculated free testosterone in ng/dL. An absent baseline or incomplete history yields `nil`. Use `try EstimationResult.freeTestosterone(totalNgPerDl:shbgNmolPerL:albuminGPerDl:)` for a measured total. Both methods default to SHBG of 30 nmol/L and albumin of 4.3 g/dL. Supply measured values to override these assumptions.

Pass timed measurements through `weightHistory` on the request or `ConcentrationInput`. Each evaluation uses the latest eligible weight, with measurements taking priority over a log at the same instant. The request weight applies before the first observation. Date-only measurements and estimated administration times are excluded.

For sublingual doses, a matching `DoseEstimationInput` named `FastFraction` takes priority over a route adjustment and the recorded duration. Supply a fraction from zero to one with no unit or unit `"1"`. Check dose diagnostics for missing details and unrecognized modifiers.

Historical replay depends on the record versions available at the cutoff. The database cannot automatically reconstruct overwritten versions. Do not use this model to determine medication doses. See [REFERENCES.md](REFERENCES.md) for parameter and labeling sources.

### Calibration 2.0.0

Calibration defaults to disabled. Select a method independently of the population model. [Configuration and diagnostics](Documents/Calibration.md) covers the profile solver, MIPD, Hybrid MIPD, EKF, OU-Kalman, Full Bayes and MCMC. The [parity fixtures](Tests/HRTDBEstimationTests/Fixtures/CalibrationParity.json) compare Swift against .NET commit `227d4db` for two synthetic histories.

### Saved preferences and custom estimators

Use one active `EstimationPreference` per profile and target. Pass the selected `PersonalPkModel` revision if the preference pins one. Omit the model argument for a population estimate. Both medication products and direct ingredient logs are supported.

```swift
let input = ConcentrationInput(asOf: cutoff, bodyWeightKg: weight, medicationLogs: logs, labReports: reports)
let result = try HormoneEstimator.engine.run(preference, model: selectedRevision, input: input)
```

Register a dictionary of algorithm IDs and functions with `EstimationEngine` to define a family of estimators with your own input and output types. The engine validates the preference and selected revision before dispatch. Algorithms interpret their own typed settings. The [data protocol](Protocols/GeneralDataProtocol.md) supports exchanging an external configuration even on a client that cannot run it.

The built-in engine uses the names of `EstimationTarget`, `EstimationModel` and `CalibrationMethod` cases as wire IDs (for example `CyproteroneAcetate`, `DualDepot` and `None`), plus a catalog ID such as `Oyama`. It rejects unknown settings, incorrect types and mismatched units. Calibration choices use text, interaction switches use Boolean values, and numeric controls use decimals. The [protocol](Protocols/GeneralDataProtocol.md#built-in-calibration-200) lists all setting names and defaults. Omitted units imply the units below.

| Scope | Setting | Unit |
| --- | --- | --- |
| Preference | `Baseline`, `MinimumDrugContribution` | Output unit (pg/mL for E2, ng/dL for T, ng/mL for CPA and BICA) |
| Testosterone preference | `Shbg`, `Albumin` | nmol/L and g/dL respectively |
| Preference | `SampleClusterHours` | h |
| Preference | `MaximumAmplitudeFold`, `MaximumAbsorptionFold`, `LogResidualScale`, `MinimumAbsorptionClusters` (integer) | 1 |
| Route adjustment | `AbsorptionRateMultiplier`, `HydrolysisRateMultiplier`, `EliminationRateMultiplier`, `ExposureMultiplier`, `GelPenetrationMultiplier`, `GelSurfaceLossMultiplier`, `FastFraction` | 1 |

A product-specific adjustment replaces the general adjustment for its compound and route. Direct logs use the general adjustment. Stored fit parameters and observations are historical evidence. A parameter contains a scalar, vector or matrix, optionally repeated at distinct instants. Each frame must contain every zero-based row and column exactly once. Only explicit adjustments affect a run before calibration. To change a fitted revision, create another revision in the same series and update the preference.

## Cryptography

The public API is written in Swift. CryptoKit provides P-256, P-384, P-521, ML-KEM-768, AES-GCM, HKDF-SHA512, and HMAC-SHA512. A private C interface calls a bundled C++20 subset of Botan 3.14.1 for the other algorithms required by the .NET implementation. The package builds without downloading dependencies.

| API | Implementation |
| --- | --- |
| PasswordKeyDerivation | Argon2id with 64 MiB of memory, 3 iterations, and 4 lanes |
| EntropyKeyDerivation | HKDF-SHA512 |
| MessageAuthentication | HMAC-SHA512 with full 64-byte tags |
| LayeredEncryption | Twofish-256-EAX inner layer and AES-256-GCM outer layer |
| StorageEncryption | Twofish-XTS and AES-XTS for equal-length storage units. Callers must provide separate integrity protection. |
| HybridExchange | P-384 ECDHE, FFDHE3072, and ML-KEM-768. Each private key permits one decapsulation. |
| HybridSignature | ECDSA-P384, RSA-PSS-3072, and HashML-DSA-65. All three signatures must verify. |

The [vendoring script](Tools/vendor-botan.sh) pins the Botan commit, build options, and local changes. The private build sets the ML-DSA domain separation byte to `0x01` for HashML-DSA. [Bridge.cpp](Sources/CHRTCrypto/Bridge.cpp) supplies the SHA-512 OID and prehash. This build uses ML-DSA exclusively for HashML-DSA.

The implementation has passed interoperability tests. The implementation has yet to undergo an independent cryptographic security audit. Run password derivation, key generation, and large file operations off the main thread.

### Extending the bundled Botan build

The vendoring script uses `--minimized-build` with an explicit `--enable-modules` list. Botan includes those modules and their dependencies. Check the `BOTAN_HAS_*` definitions in [botan_all.h](Sources/CHRTCrypto/botan_all.h) before adding an algorithm. For a single missing module, add its name to the list and regenerate the sources.

If new algorithms require frequent changes to the list, consider switching to [Botan's default module selection](https://botan.randombit.net/handbook/building.html). Platform support still limits the available modules. Experimental modules and features requiring external libraries may need explicit opt-in.

1. In [vendor-botan.sh](Tools/vendor-botan.sh#L10), remove `--minimized-build` and the entire `--enable-modules=...` line. Keep the pinned commit, amalgamation settings, and HashML-DSA patch. Review that patch before adding standard ML-DSA because it changes domain separation for every ML-DSA caller in this build.
2. From the repository root, run the following commands. Regeneration requires Git, Python 3, and network access.

   ```sh
   sh Tools/vendor-botan.sh
   git diff --stat
   swift test --filter HRTDBCryptographyTests
   swift test -c release
   ```

3. Confirm the required modules in the generated header. Check builds on the supported Apple platforms and compare clean build times and release binary sizes before adopting the broader build. Commit the script and regenerated `botan_all.h` and `botan_all.cpp` together.

To expose a new algorithm to Swift, add the C declaration in [CHRTCrypto.h](Sources/CHRTCrypto/include/CHRTCrypto.h), implement it in [Bridge.cpp](Sources/CHRTCrypto/Bridge.cpp), and add the Swift wrapper and interoperability tests.

## Verification

```sh
swift test
swift test -c release
swift format lint --strict -r Package.swift Sources/HRTDB* Tests
```

The standard tests use Swift Testing and bundled synthetic fixtures. The [estimation fixtures](Tests/HRTDBEstimationTests/Fixtures/Cases.json) cover 184 .NET estimator calls, including 60 [patch cases](Tests/HRTDBEstimationTests/Fixtures/Patches.json) and 20 [nasal, implant, and patch-cutoff cases](Tests/HRTDBEstimationTests/Fixtures/NasalAndImplants.json). They include valid and invalid inputs, multiple sampling times, calibration, and diagnostics. Other tests cover full database round trips, all 117 products, 729 lab unit combinations, profile isolation, incorrect keys, and tampered signatures.

The live interoperability test runs separately on macOS. It requires the .NET 10 SDK or later and the original project's Debug test assemblies. After building the .NET project, run the following command.

```sh
Tools/Interop/run.sh
```

The script accepts an optional path to the `HRTDB.Data.Tests/bin/Debug/net10.0` directory. It builds a standalone .NET peer in a temporary directory and uses pipes to test key exchange, signatures, and full encrypted dataset round trips in both directions. Each process keeps its own private keys. The standard `swift test` command skips the live peer.

## License

[HRTDB MIT License](LICENSE) · [Botan License](Botan-LICENSE.txt)
