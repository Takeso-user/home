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
}
