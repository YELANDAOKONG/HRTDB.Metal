# HRTDB for Apple platforms

HRTDB 是面向 Apple 应用的 Swift 程序库，用于管理个人 HRT 记录。移植基线为同级 .NET 项目 HRTDB 的 `659449d`。Swift 6.3 及以上，最低系统版本为 iOS、iPadOS、macOS、Mac Catalyst、watchOS、tvOS 和 visionOS 26。构建和运行库、执行常规单元测试都无需 .NET。

## 接入项目

在 Xcode 中通过 **File → Add Package Dependencies → Add Local** 选择包含 [Package.swift](Package.swift) 的目录。每个产品有独立的 SwiftPM target、Xcode scheme 和测试 target。使用全部功能时选择 `HRTDB` 并写 `import HRTDB`。也可按下表仅链接需要的产品，直接使用领域类型时加上 `import HRTDBDomain`。

| 产品 | 功能 | 直接依赖 |
| --- | --- | --- |
| HRTDBDomain | 19 种带跟踪信息的记录、UTC 时间、成分、单位换算、用药计划和库存 | Foundation |
| HRTDBCatalog | 117 个产品预设、别名、标签市场和来源 | HRTDBDomain |
| HRTDBCryptography | 密钥派生、加密、混合密钥交换和签名 | CryptoKit、内部 CHRTCrypto |
| HRTDBData | 快照验证、JSON、YAML、BSON、加密文件 | HRTDBDomain、HRTDBCryptography |
| HRTDBEntities | SwiftData 持久化、修订检查和事务 | HRTDBDomain、HRTDBData、HRTDBCryptography |
| HRTDBEstimation | E2 和睾酮浓度估算、校准和诊断 | HRTDBDomain |
| HRTDB | 通过 `@_exported import` 统一导出以上模块 | 上述六个产品 |

采用 SwiftPM 的应用可以在清单中使用以下声明。

```swift
// dependencies
.package(path: "../HRTDB.Metal")

// app target dependencies
.product(name: "HRTDB", package: "HRTDB.Metal")
```

## 保存与读取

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

- 无参数的 `HrtDbContext()` 建立内存库。磁盘库使用 `try HrtDbContext(url: fileURL, protection: .encrypted(key))` 或显式选择 `.plaintext`。应用负责保存和恢复同一把 CryptoKit `SymmetricKey`，至少 256 位。库不管理钥匙串。
- 每个数据库共享一个 actor 实例。通过 `try await db.read()` 取得快照及修订 ID，在 `try await db.transaction(expecting: revision.id) { ... }` 内编辑。闭包结束后会捕获剂量快照、更新跟踪时间并校验关联。遇到冲突会抛出 `HRTError.conflict`，调用方重新读取后决定如何合并。
- SwiftData 按根记录存储负载，子记录随父记录保存。读写会装入整套数据并校验关联，适合个人资料库。修订检查以同一个 actor 为边界，没有提供多进程写入协调。加密模式保护记录负载和清单，数据库仍可见记录类型、UUID、数量和负载长度。
- `LocalDate` 保留日期，`LocalTime` 使用七位小数的 UTC 时刻，`Instant` 保留 100 ns 精度。未知时间传 nil。通过 `Instant.date` 转为 Foundation Date 时可能损失末位精度。
- `MedicationCatalog` 包含 44 个成分定义，`BuiltInLabMarkers.entries` 包含 29 个指标。药品预设生成新的记录，产品代码、库存批号和记录 ID 各自独立。历史剂量更正保留原配方和换算系数。记录库存批次不会自动扣减库存，使用 `InventoryLot.record` 记录交易。
- 独立给药使用 `MedicationLog.captureDirectDose`。用 `MedicationPlan.occurrences(on:)` 展开某个 UTC 日的计划，再用 `linkSchedule` 链接记录。计划量和实际量分别保存。

## 与 .NET 交换数据

SwiftData 与 EF Core 的 SQLite 表结构不同。请在 .NET 端导出[通用数据协议](Protocols/GeneralDataProtocol.md)文件后导入。导入前可以先读取并检查快照，`replace` 会替换整个资料库，保留输入的历史 ID、时间和剂量快照。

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

- `HrtDbData.export` 和 `decode` 操作内存数据，`write` 和 `read` 根据扩展名处理文件。支持 `.json`、`.yaml`、`.yml` 和 `.bson`。明文调用省略 credentials。加密调用使用 `.password(...)` 或 `.key(...)`，格式是认证数据的一部分。单个协议对象使用 `HrtDbSerialization`，它不检查整个资料库的关联。
- 当前协议版本为 `0.0.0.0`。`PkObservation.Residual` 是必填的 Decimal，值为零时也必须写入。导入时先验证字段存在且格式正确，再以拟合时的 `Observed - Predicted` 计算残差。Swift 的 `.dotNet` 和 `.protocolDraft` 现在输出相同。早期草案中缺少此字段的观测记录需要先补上计算值。
- YAML 读写针对 HRTDB 的受限语法，包括原版生成的缩进映射、序列和 JSON 风格标量。字符串值需要引号。不提供通用 YAML 的标签、别名、合并、多文档及全部多行语法。
- 需要精确小数时优先使用 `Decimal(string:)` 并明确小数点区域设置。协议限制为 96 位十进制系数和最多 28 位小数，Swift 的 Decimal 字面量可能先经过 Double。

## 浓度估算

`HormoneEstimator.run(_:medicationLogs:labReports:)` 接受带有档案 ID、体重、UTC 截止时间、模型及校准方式的 `EstimationRequest`。通过 `result.at(instant)` 查询任意时刻。可选的参数集包括 HRTDB、Recorder、Transmtf、Kira、Oyama 和 Featherline。调用不会写回数据库。

未指定内源基线时只返回外源贡献，历史不完整时总量为空。校准需要明确基线和对应检验指标 ID。请一并读取剂量诊断、检验诊断、计划佩戴标志和吸收率证据。历史回放依赖截止时可用的记录版本，数据库不自动重建已覆盖的历史版本。此模型不用于决定用药剂量。相关参数和标签来源见 [REFERENCES.md](REFERENCES.md)。

## 密码学实现

公开接口为 Swift。CryptoKit 提供 P-256、P-384、P-521、ML-KEM-768、AES-GCM 和 HKDF-SHA512。原版所需的其他组件通过私有 C 接口调用随包提供的 Botan 3.14.1 C++20 精简版。构建无需下载依赖。

| 接口 | 对应实现 |
| --- | --- |
| PasswordKeyDerivation | Argon2id，64 MiB、3 次迭代、4 路并行 |
| EntropyKeyDerivation | HKDF-SHA512 |
| LayeredEncryption | 内层 Twofish-256-EAX，外层 AES-256-GCM |
| StorageEncryption | Twofish-XTS 和 AES-XTS，等长存储单元，需另外保护完整性 |
| HybridExchange | P-384 ECDHE、FFDHE3072、ML-KEM-768，私钥仅允许解封装一次 |
| HybridSignature | ECDSA-P384、RSA-PSS-3072、HashML-DSA-65，三部分均须验证通过 |

[复现脚本](Tools/vendor-botan.sh)固定了 Botan 提交、构建选项和本地改动。私有构建中 ML-DSA 的域分隔字节按 HashML-DSA 设置为 0x01，由 [Bridge.cpp](Sources/CHRTCrypto/Bridge.cpp) 提供 SHA-512 OID 和预哈希。该构建只用于这里的 HashML-DSA 路径。已做互通验证，尚未经过独立密码学安全审计。口令派生、密钥生成和大文件处理属于计算密集型操作，应用应在主线程之外执行。

## 验证

```sh
swift test
swift test -c release
swift format lint --strict -r Package.swift Sources/HRTDB* Tests
```

常规测试使用 Swift Testing 和随包提供的合成样本。[估算对照数据](Tests/HRTDBEstimationTests/Fixtures/Cases.json)来自原项目 39 个测试方法的 104 次估算调用，包含成功和失败输入、多个采样点、校准及诊断。另有全量资料库往返、所有 117 个产品、729 个检验单位组合、跨档案隔离、错误密钥和签名篡改等测试。

实际跨运行时测试仅在 macOS 上单独启动。它使用 .NET 10 或更新 SDK 和原项目的 Debug 测试程序集。构建过原项目后执行以下命令。

```sh
Tools/Interop/run.sh
```

脚本也接受参数指定 `HRTDB.Data.Tests/bin/Debug/net10.0` 所在目录。它在临时目录构建独立 .NET 进程，通过管道验证双向密钥交换、签名和完整加密数据往返。私钥留在各自进程。常规 `swift test` 不启动该进程。

## 许可

[HRTDB MIT 许可](LICENSE) · [Botan 许可](Botan-LICENSE.txt)
