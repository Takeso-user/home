import Foundation

public struct CloudSyncResult: Equatable, Codable {
    public let code: String
    public let editToken: String
    public let byteSize: Int
    public let workoutCount: Int
    public let watchUrl: String
    public let shareUrl: String
    public let updatedAt: String

    public init(
        code: String,
        editToken: String,
        byteSize: Int,
        workoutCount: Int,
        watchUrl: String,
        shareUrl: String,
        updatedAt: String
    ) {
        self.code = code
        self.editToken = editToken
        self.byteSize = byteSize
        self.workoutCount = workoutCount
        self.watchUrl = watchUrl
        self.shareUrl = shareUrl
        self.updatedAt = updatedAt
    }
}

public enum CloudSyncError: LocalizedError, Equatable {
    case invalidUrl
    case emptyPlans
    case invalidResponse
    case serverError(String)

    public var errorDescription: String? {
        switch self {
        case .invalidUrl: return "Invalid Sync API URL"
        case .emptyPlans: return "No workouts to upload"
        case .invalidResponse: return "Invalid response from Sync API"
        case .serverError(let msg): return msg
        }
    }
}

/// Uploads Strength HUD v2 plans to the Railway/R2 Sync API (`POST /v1/sync-bundle`)
/// to obtain a 6-character Sync Code fallback for Garmin Connect IQ Settings.
public enum CloudSyncClient {

    public static let defaultApiBaseUrl = "https://api.strengthhud.app"

    public static func buildUploadPayload(
        plans: [WorkoutPlan],
        catalog: [CatalogExercise],
        lang: String = "en",
        existingCode: String? = nil,
        editToken: String? = nil
    ) throws -> Data {
        guard !plans.isEmpty else { throw CloudSyncError.emptyPlans }

        var payload: [String: Any] = [
            "version": 2,
            "defaultRestSec": 90,
            "transitionRestSec": 90,
            "catalog": catalog.prefix(40).map { $0.toWatchDict(lang: lang) },
            "workouts": plans.prefix(15).map { $0.toWatchDict() }
        ]
        if let code = existingCode?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty {
            payload["code"] = code
        }
        if let token = editToken?.trimmingCharacters(in: .whitespacesAndNewlines), !token.isEmpty {
            payload["editToken"] = token
        }
        return try JSONSerialization.data(withJSONObject: payload, options: [])
    }

    public static func parseUploadResponse(data: Data, statusCode: Int) throws -> CloudSyncResult {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CloudSyncError.invalidResponse
        }
        if statusCode < 200 || statusCode >= 300 {
            let msg = (obj["error"] as? String) ?? "HTTP \(statusCode)"
            throw CloudSyncError.serverError(msg)
        }
        guard let code = obj["code"] as? String, !code.isEmpty else {
            throw CloudSyncError.invalidResponse
        }
        return CloudSyncResult(
            code: code,
            editToken: (obj["editToken"] as? String) ?? "",
            byteSize: (obj["byteSize"] as? Int) ?? 0,
            workoutCount: (obj["workoutCount"] as? Int) ?? 0,
            watchUrl: (obj["watchUrl"] as? String) ?? "",
            shareUrl: (obj["shareUrl"] as? String) ?? "",
            updatedAt: (obj["updatedAt"] as? String) ?? ""
        )
    }

    public static func uploadBundle(
        apiBaseUrl: String = defaultApiBaseUrl,
        plans: [WorkoutPlan],
        catalog: [CatalogExercise],
        lang: String = "en",
        existingCode: String? = nil,
        editToken: String? = nil,
        session: URLSession = .shared
    ) async throws -> CloudSyncResult {
        let trimmed = apiBaseUrl.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(trimmed)/v1/sync-bundle") else {
            throw CloudSyncError.invalidUrl
        }
        let body = try buildUploadPayload(
            plans: plans,
            catalog: catalog,
            lang: lang,
            existingCode: existingCode,
            editToken: editToken
        )

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = editToken, !token.isEmpty {
            req.setValue(token, forHTTPHeaderField: "X-Edit-Token")
        }
        req.httpBody = body
        req.timeoutInterval = 15

        let (data, response) = try await session.data(for: req)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 500
        return try parseUploadResponse(data: data, statusCode: statusCode)
    }

    // MARK: - Watch-First Hardware Pairing (v2.1)

    /// Extracts a 6-character pairing code from either a raw code ("3Z2-MTT") or a QR URL
    /// ("https://api.strengthhud.app/p/3Z2MTT", "https://.../?pair=3Z2MTT", "strengthhud-ciq://pair?code=3Z2MTT").
    public static func extractPairCode(from raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let url = URL(string: trimmed), let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            if let q = comps.queryItems?.first(where: { $0.name == "pair" || $0.name == "code" })?.value {
                let clean = q.uppercased().filter { $0.isLetter || $0.isNumber }
                if clean.count >= 6 { return String(clean.prefix(6)) }
            }
            let parts = url.pathComponents.filter { $0 != "/" }
            if parts.count >= 2 && parts[parts.count - 2].lowercased() == "p" {
                let clean = parts.last!.uppercased().filter { $0.isLetter || $0.isNumber }
                if clean.count >= 6 { return String(clean.prefix(6)) }
            }
        }

        let clean = trimmed.uppercased().filter { $0.isLetter || $0.isNumber }
        return clean.count == 6 ? clean : nil
    }

    public struct WatchPairResult: Equatable, Codable {
        public let workspaceId: String
        public let editToken: String
        public let watchId: String

        public init(workspaceId: String, editToken: String, watchId: String) {
            self.workspaceId = workspaceId
            self.editToken = editToken
            self.watchId = watchId
        }
    }

    public static func buildPairClaimPayload(
        pairCode: String? = nil,
        watchId: String? = nil,
        workspaceId: String? = nil,
        editToken: String? = nil
    ) throws -> Data {
        var payload: [String: Any] = [:]
        if let code = pairCode?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty {
            payload["pairCode"] = code.uppercased().replacingOccurrences(of: "-", with: "")
        }
        if let wid = watchId?.trimmingCharacters(in: .whitespacesAndNewlines), !wid.isEmpty {
            payload["watchId"] = wid
        }
        if let ws = workspaceId?.trimmingCharacters(in: .whitespacesAndNewlines), !ws.isEmpty {
            payload["workspaceId"] = ws
        }
        if let tok = editToken?.trimmingCharacters(in: .whitespacesAndNewlines), !tok.isEmpty {
            payload["editToken"] = tok
        }
        return try JSONSerialization.data(withJSONObject: payload, options: [])
    }

    public static func parsePairClaimResponse(data: Data, statusCode: Int) throws -> WatchPairResult {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CloudSyncError.invalidResponse
        }
        if statusCode < 200 || statusCode >= 300 {
            throw CloudSyncError.serverError((obj["error"] as? String) ?? "HTTP \(statusCode)")
        }
        guard let ws = obj["workspaceId"] as? String, !ws.isEmpty,
              let wid = obj["watchId"] as? String, !wid.isEmpty else {
            throw CloudSyncError.invalidResponse
        }
        return WatchPairResult(
            workspaceId: ws,
            editToken: (obj["editToken"] as? String) ?? "",
            watchId: wid
        )
    }

    public static func claimWatchPairing(
        apiBaseUrl: String = defaultApiBaseUrl,
        pairCode: String? = nil,
        watchId: String? = nil,
        workspaceId: String? = nil,
        editToken: String? = nil,
        session: URLSession = .shared
    ) async throws -> WatchPairResult {
        let trimmed = apiBaseUrl.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(trimmed)/v1/watch/pair/claim") else {
            throw CloudSyncError.invalidUrl
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = editToken, !token.isEmpty {
            req.setValue(token, forHTTPHeaderField: "X-Edit-Token")
        }
        req.httpBody = try buildPairClaimPayload(pairCode: pairCode, watchId: watchId, workspaceId: workspaceId, editToken: editToken)
        req.timeoutInterval = 15

        let (data, response) = try await session.data(for: req)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 500
        return try parsePairClaimResponse(data: data, statusCode: statusCode)
    }

    public static func pushWorkspacePlans(
        apiBaseUrl: String = defaultApiBaseUrl,
        workspaceId: String,
        editToken: String,
        plans: [WorkoutPlan],
        catalog: [CatalogExercise],
        lang: String = "en",
        session: URLSession = .shared
    ) async throws -> Int {
        let trimmed = apiBaseUrl.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(trimmed)/v1/workspace/\(workspaceId)/plans") else {
            throw CloudSyncError.invalidUrl
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(editToken, forHTTPHeaderField: "X-Edit-Token")
        req.httpBody = try buildUploadPayload(plans: plans, catalog: catalog, lang: lang)
        req.timeoutInterval = 15

        let (data, response) = try await session.data(for: req)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 500
        guard statusCode >= 200 && statusCode < 300,
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            let errObj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            throw CloudSyncError.serverError((errObj?["error"] as? String) ?? "HTTP \(statusCode)")
        }
        return (obj["workoutCount"] as? Int) ?? plans.count
    }
}
