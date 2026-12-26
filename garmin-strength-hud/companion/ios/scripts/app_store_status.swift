#!/usr/bin/env swift
import Foundation
import CryptoKit

// MARK: - Helper Functions

func base64url(_ data: Data) -> String {
    return data.base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .trimmingCharacters(in: CharacterSet(charactersIn: "="))
}

func loadEnvFile(at path: String) -> [String: String] {
    guard let content = try? String(contentsOfFile: path, encoding: .utf8) else { return [:] }
    var env: [String: String] = [:]
    for line in content.components(separatedBy: .newlines) {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
        let parts = trimmed.split(separator: "=", maxSplits: 1).map(String.init)
        if parts.count == 2 {
            let key = parts[0].trimmingCharacters(in: .whitespaces)
            var val = parts[1].trimmingCharacters(in: .whitespaces)
            if (val.hasPrefix("\"") && val.hasSuffix("\"")) || (val.hasPrefix("'") && val.hasSuffix("'")) {
                val = String(val.dropFirst().dropLast())
            }
            env[key] = val
        }
    }
    return env
}

// MARK: - Configuration Detection

var env: [String: String] = [:]
let searchPaths = [
    "./.env",
    "./scripts/.env",
    "../.env",
    "/Users/sergiuszmalcew/projects/ukrlat/.env"
]

for p in searchPaths {
    let resolved = NSString(string: p).expandingTildeInPath
    if FileManager.default.fileExists(atPath: resolved) {
        let loaded = loadEnvFile(at: resolved)
        for (k, v) in loaded where env[k] == nil {
            env[k] = v
        }
    }
}

// Process environment variables override
for (k, v) in ProcessInfo.processInfo.environment {
    env[k] = v
}

let keyId = env["APPLE_KEY_ID"] ?? "XFFL8G5R5T"
let issuerId = env["APPLE_ISSUER_ID"] ?? "da827854-990e-48b1-b23c-e0afb4693929"
var privateKeyPem = env["APPLE_PRIVATE_KEY"]
let bundleId = env["APPLE_BUNDLE_ID"] ?? "pl.sergiuszmalcew.strengthhud"

if privateKeyPem == nil || privateKeyPem?.isEmpty == true {
    let candidateKeyPaths = [
        env["APPLE_PRIVATE_KEY_PATH"],
        "./AuthKey_\(keyId).p8",
        "./scripts/AuthKey_\(keyId).p8",
        "../AuthKey_\(keyId).p8",
        "/Users/sergiuszmalcew/projects/ukrlat/AuthKey_\(keyId).p8",
        "/Users/sergiuszmalcew/projects/ukrlat/.env"
    ].compactMap { $0 }
    
    for kp in candidateKeyPaths {
        let resolved = NSString(string: kp).expandingTildeInPath
        if FileManager.default.fileExists(atPath: resolved) {
            if let content = try? String(contentsOfFile: resolved, encoding: .utf8), content.contains("BEGIN PRIVATE KEY") {
                privateKeyPem = content
                break
            }
        }
    }
}

guard let pemString = privateKeyPem, !pemString.isEmpty else {
    print("❌ Error: App Store Connect API Private Key not found.")
    print("   Please provide APPLE_PRIVATE_KEY or path to AuthKey_\(keyId).p8 in .env")
    exit(1)
}

// MARK: - JWT Token Generation

func generateJWT(keyId: String, issuerId: String, pem: String) throws -> String {
    let privateKey = try P256.Signing.PrivateKey(pemRepresentation: pem)
    
    let headerDict = [
        "alg": "ES256",
        "kid": keyId,
        "typ": "JWT"
    ]
    let headerData = try JSONSerialization.data(withJSONObject: headerDict)
    
    let now = Int(Date().timeIntervalSince1970)
    let payloadDict: [String: Any] = [
        "iss": issuerId,
        "iat": now,
        "exp": now + 1200,
        "aud": "appstoreconnect-v1"
    ]
    let payloadData = try JSONSerialization.data(withJSONObject: payloadDict)
    
    let signingInput = "\(base64url(headerData)).\(base64url(payloadData))"
    guard let inputData = signingInput.data(using: .utf8) else {
        throw NSError(domain: "JWT", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode signing input"])
    }
    
    let signature = try privateKey.signature(for: inputData)
    let token = "\(signingInput).\(base64url(signature.rawRepresentation))"
    return token
}

let jwtToken: String
do {
    jwtToken = try generateJWT(keyId: keyId, issuerId: issuerId, pem: pemString)
} catch {
    print("❌ Failed to create JWT token: \(error)")
    exit(1)
}

// MARK: - API Client

func fetchAppleApi(path: String) -> [String: Any]? {
    let urlString = path.hasPrefix("http") ? path : "https://api.appstoreconnect.apple.com/v1\(path)"
    guard let url = URL(string: urlString) else { return nil }
    
    var request = URLRequest(url: url)
    request.addValue("Bearer \(jwtToken)", forHTTPHeaderField: "Authorization")
    request.addValue("application/json", forHTTPHeaderField: "Content-Type")
    
    var result: [String: Any]?
    let semaphore = DispatchSemaphore(value: 0)
    
    URLSession.shared.dataTask(with: request) { data, response, error in
        defer { semaphore.signal() }
        guard let data = data else { return }
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            result = json
        }
    }.resume()
    
    semaphore.wait()
    return result
}

// MARK: - Dashboard Presentation

print("==========================================")
print("🚀 Strength HUD Live Status Dashboard")
print("==========================================")
print("\n🍎 [Apple App Store Connect (Strength HUD iOS)]")

// 1. Fetch App Information
var appId = env["APPLE_APP_ID"]
var appName = "BibleReader"

let appResponse = fetchAppleApi(path: "/apps?filter[bundleId]=\(bundleId)")
if let appData = (appResponse?["data"] as? [[String: Any]])?.first {
    appId = appData["id"] as? String ?? appId
    if let attrs = appData["attributes"] as? [String: Any] {
        appName = attrs["name"] as? String ?? appName
    }
}

guard let targetAppId = appId else {
    print("  ❌ Could not resolve App ID for bundle \(bundleId)")
    exit(1)
}

print("  ✓ App Name:          \(appName)")
print("  ✓ Bundle ID:         \(bundleId)")
print("  ✓ App ID:            \(targetAppId)")

func stateLabelForAppStore(_ rawState: String) -> String {
    switch rawState {
    case "PREPARE_FOR_SUBMISSION":
        return "Prepare for Submission (Черновик)"
    case "WAITING_FOR_REVIEW":
        return "Waiting for Review (⏳ В очереди на проверку)"
    case "IN_REVIEW":
        return "In Review (🔍 Проверяется модератором Apple)"
    case "READY_FOR_SALE", "READY_FOR_DISTRIBUTION":
        return "Ready for Sale (✅ Опубликовано в App Store)"
    case "REJECTED":
        return "Rejected (❌ Отклонено)"
    case "DEVELOPER_REJECTED":
        return "Developer Rejected (Отменено разработчиком)"
    case "METADATA_REJECTED":
        return "Metadata Rejected (❌ Отклонены метаданные)"
    case "INVALID_BINARY":
        return "Invalid Binary (❌ Проблема с бинарником)"
    case "PENDING_DEVELOPER_RELEASE":
        return "Pending Developer Release (⏳ Ожидает ручного выпуска разработчиком)"
    case "PENDING_APPLE_RELEASE":
        return "Pending Apple Release (⏳ Ожидает выпуска Apple)"
    case "REPLACED_WITH_NEW_VERSION":
        return "Replaced With New Version"
    default:
        return rawState
    }
}

func stateLabelForBeta(_ rawState: String) -> String {
    switch rawState {
    case "IN_BETA_TESTING":
        return "IN_BETA_TESTING (✅ Доступен тестировщикам)"
    case "WAITING_FOR_BETA_REVIEW":
        return "WAITING_FOR_BETA_REVIEW (⏳ В очереди на Beta App Review)"
    case "IN_BETA_REVIEW":
        return "IN_BETA_REVIEW (🔍 На проверке Beta App Review)"
    case "READY_FOR_BETA_SUBMISSION":
        return "READY_FOR_BETA_SUBMISSION (⚠️ Готово к отправке, не отправлено в external)"
    case "BETA_APPROVED":
        return "BETA_APPROVED (✅ Одобрено для внешнего тестирования)"
    case "BETA_REJECTED":
        return "BETA_REJECTED (❌ Отклонено Beta App Review)"
    case "EXPIRED":
        return "EXPIRED (⌛ Срок действия билда истёк)"
    case "PROCESSING":
        return "PROCESSING (⏳ Обрабатывается)"
    case "MISSING_EXPORT_COMPLIANCE":
        return "MISSING_EXPORT_COMPLIANCE (⚠️ Не указан Export Compliance)"
    default:
        return rawState
    }
}

// 2. Fetch App Store Versions (Published vs In-Flight)
let versionsResponse = fetchAppleApi(path: "/apps/\(targetAppId)/appStoreVersions?filter[platform]=IOS&include=build&limit=10")
let versions = versionsResponse?["data"] as? [[String: Any]] ?? []
let versionIncluded = versionsResponse?["included"] as? [[String: Any]] ?? []
var buildsById: [String: [String: Any]] = [:]
for inc in versionIncluded where (inc["type"] as? String) == "builds" {
    if let bid = inc["id"] as? String {
        buildsById[bid] = inc
    }
}

func attachedBuildNumber(for versionObj: [String: Any]) -> String? {
    let rels = versionObj["relationships"] as? [String: Any]
    let buildData = (rels?["build"] as? [String: Any])?["data"] as? [String: Any]
    guard let bid = buildData?["id"] as? String else { return nil }
    return (buildsById[bid]?["attributes"] as? [String: Any])?["version"] as? String
}

let liveVersion = versions.first {
    let st = (($0["attributes"] as? [String: Any])?["appStoreState"] as? String)
        ?? (($0["attributes"] as? [String: Any])?["appVersionState"] as? String) ?? ""
    return st == "READY_FOR_SALE" || st == "READY_FOR_DISTRIBUTION"
}

let inFlightVersion = versions.first {
    let st = (($0["attributes"] as? [String: Any])?["appStoreState"] as? String)
        ?? (($0["attributes"] as? [String: Any])?["appVersionState"] as? String) ?? ""
    return st != "READY_FOR_SALE" && st != "READY_FOR_DISTRIBUTION" && st != "REPLACED_WITH_NEW_VERSION"
} ?? versions.first

print("\n📦 [App Store Release Status]")
if let live = liveVersion {
    let attrs = live["attributes"] as? [String: Any] ?? [:]
    let ver = attrs["versionString"] as? String ?? "N/A"
    let st = (attrs["appStoreState"] as? String) ?? (attrs["appVersionState"] as? String) ?? "READY_FOR_SALE"
    let bNum = attachedBuildNumber(for: live)
    let buildSuffix = bNum.map { " (build \($0))" } ?? ""
    print("  ✓ Published (Live):  \(ver)\(buildSuffix) — \(stateLabelForAppStore(st))")
    print("  ✓ App Store URL:     https://apps.apple.com/app/id\(targetAppId)")
} else {
    print("  • Published (Live):  Not published yet (⏳ Ещё не вышло в App Store)")
}

if let current = inFlightVersion, (current["id"] as? String) != (liveVersion?["id"] as? String) {
    let attrs = current["attributes"] as? [String: Any] ?? [:]
    let ver = attrs["versionString"] as? String ?? "N/A"
    let rawState = (attrs["appStoreState"] as? String) ?? (attrs["appVersionState"] as? String) ?? "UNKNOWN"
    let releaseType = attrs["releaseType"] as? String ?? "?"
    let bNum = attachedBuildNumber(for: current)
    let buildSuffix = bNum.map { " (build \($0))" } ?? ""
    print("  ✓ Current / Review:  \(ver)\(buildSuffix) — \(stateLabelForAppStore(rawState)) [releaseType: \(releaseType)]")
    if rawState == "PENDING_DEVELOPER_RELEASE" {
        print("    👉 Одобрено Apple! Откройте App Store Connect → Release This Version для публикации.")
    } else if rawState == "REJECTED" || rawState == "METADATA_REJECTED" {
        print("    👉 Проверьте причины отказа в Resolution Center на appstoreconnect.apple.com.")
    }
}

// 2b. Public iTunes Lookup check (what end users actually see in public App Store)
let lookupSem = DispatchSemaphore(value: 0)
var lookupText = "Не проверено"
if let lookupUrl = URL(string: "https://itunes.apple.com/lookup?id=\(targetAppId)") {
    var req = URLRequest(url: lookupUrl)
    req.timeoutInterval = 10
    URLSession.shared.dataTask(with: req) { data, _, err in
        defer { lookupSem.signal() }
        if let err = err {
            lookupText = "Ошибка запроса (\(err.localizedDescription))"
            return
        }
        guard let data = data,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            lookupText = "Некорректный ответ iTunes Lookup"
            return
        }
        let count = json["resultCount"] as? Int ?? 0
        if count > 0, let first = (json["results"] as? [[String: Any]])?.first {
            let pubVer = first["version"] as? String ?? "?"
            let relDate = first["currentVersionReleaseDate"] as? String ?? "?"
            let viewUrl = first["trackViewUrl"] as? String ?? "https://apps.apple.com/app/id\(targetAppId)"
            lookupText = "✅ Доступно публично: v\(pubVer) (выпущено: \(relDate)) — \(viewUrl)"
        } else {
            lookupText = "Ещё не индексируется публично (resultCount=0)"
        }
    }.resume()
    _ = lookupSem.wait(timeout: .now() + 12)
}
print("  ✓ Public Storefront: \(lookupText)")

// 3. Fetch Builds & TestFlight Internal/External Status
var buildsResponse = fetchAppleApi(path: "/builds?filter[app]=\(targetAppId)&sort=-uploadedDate&limit=10")
if buildsResponse?["data"] == nil {
    buildsResponse = fetchAppleApi(path: "/apps/\(targetAppId)/builds?limit=10")
}
print("\n✈️ [TestFlight Status]")
if let builds = buildsResponse?["data"] as? [[String: Any]], !builds.isEmpty {
    let sortedBuilds = builds.sorted { b1, b2 in
        let d1 = (b1["attributes"] as? [String: Any])?["uploadedDate"] as? String ?? ""
        let d2 = (b2["attributes"] as? [String: Any])?["uploadedDate"] as? String ?? ""
        return d1 > d2
    }
    if let latestBuild = sortedBuilds.first {
        let latestBuildId = latestBuild["id"] as? String ?? ""
        let attrs = latestBuild["attributes"] as? [String: Any] ?? [:]
        let buildVersion = attrs["version"] as? String ?? "N/A"
        let uploadedDate = attrs["uploadedDate"] as? String ?? "N/A"
        let procState = attrs["processingState"] as? String ?? "UNKNOWN"
        
        var procLabel = procState
        if procState == "VALID" {
            procLabel = "VALID (✅ Обработана)"
        } else if procState == "PROCESSING" {
            procLabel = "PROCESSING (⏳ Обрабатывается Apple)"
        } else if procState == "FAILED" {
            procLabel = "FAILED (❌ Ошибка обработки)"
        }
        
        print("  ✓ Latest Build:      \(buildVersion) (\(uploadedDate))")
        print("  ✓ Build Processing:  \(procLabel)")

        if !latestBuildId.isEmpty,
           let betaResp = fetchAppleApi(path: "/builds/\(latestBuildId)?include=buildBetaDetail,betaAppReviewSubmission,betaGroups"),
           let included = betaResp["included"] as? [[String: Any]] {
            var internalState = "?"
            var externalState = "?"
            var autoNotify = false
            var betaReviewState: String?
            var groupSummaries: [String] = []

            for item in included {
                let t = item["type"] as? String ?? ""
                let a = item["attributes"] as? [String: Any] ?? [:]
                if t == "buildBetaDetails" {
                    internalState = a["internalBuildState"] as? String ?? "?"
                    externalState = a["externalBuildState"] as? String ?? "?"
                    autoNotify = a["autoNotifyEnabled"] as? Bool ?? false
                } else if t == "betaAppReviewSubmissions" {
                    betaReviewState = a["betaReviewState"] as? String
                } else if t == "betaGroups" {
                    let gName = a["name"] as? String ?? "?"
                    let isInt = a["isInternalGroup"] as? Bool ?? false
                    let pub = a["publicLink"] as? String
                    let tag = isInt ? "internal" : "external"
                    groupSummaries.append("\(gName) [\(tag)]" + (pub.map { " (\($0))" } ?? ""))
                }
            }

            print("  ✓ TF Internal:       \(stateLabelForBeta(internalState))")
            print("  ✓ TF External:       \(stateLabelForBeta(externalState)) | autoNotify=\(autoNotify)")
            if let br = betaReviewState {
                print("  ✓ Beta App Review:   \(br)")
            }
            if !groupSummaries.isEmpty {
                print("  ✓ TestFlight Groups: \(groupSummaries.joined(separator: "; "))")
            }
        }

        if sortedBuilds.count > 1 {
            let previous = sortedBuilds.dropFirst().map { ($0["attributes"] as? [String: Any])?["version"] as? String ?? "?" }
            print("  ✓ Previous Builds:   \(previous.joined(separator: ", "))")
        }
    }
} else {
    print("  ✓ Latest Build:      None uploaded yet")
}

// 4. Fetch Review Submissions
print("\n📝 [App Review Submissions]")
let submissionsResponse = fetchAppleApi(path: "/reviewSubmissions?filter[app]=\(targetAppId)&limit=3")
if let submissions = submissionsResponse?["data"] as? [[String: Any]], let latestSub = submissions.first {
    let attrs = latestSub["attributes"] as? [String: Any] ?? [:]
    let state = attrs["state"] as? String ?? "UNKNOWN"
    let submittedDate = attrs["submittedDate"] as? String
    print("  ✓ Review Submission: State: \(state)" + (submittedDate.map { " (\($0))" } ?? ""))
} else {
    print("  ✓ Review Submission: None (Черновик / Не отправлено на финальное ревью)")
}

print("\n==========================================")
