package pl.sergiuszmalcew.strengthhud.core

import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL

data class CloudSyncResult(
    val code: String,
    val editToken: String,
    val byteSize: Int,
    val workoutCount: Int,
    val watchUrl: String,
    val shareUrl: String,
    val updatedAt: String
)

/**
 * Uploads Strength HUD v2 workouts to the Railway/R2 Sync API (`POST /v1/sync-bundle`)
 * to obtain a 6-character Sync Code fallback for Garmin Connect IQ Settings.
 */
object CloudSyncClient {

    const val DEFAULT_API_BASE_URL = "https://api.strengthhud.app"

    fun buildUploadPayload(
        plans: List<WorkoutPlan>,
        catalog: List<CatalogExercise>,
        lang: String = "en",
        existingCode: String? = null,
        editToken: String? = null
    ): JSONObject {
        require(plans.isNotEmpty()) { "No workouts to upload" }

        val catalogArr = JSONArray()
        for (item in catalog.take(40)) {
            catalogArr.put(JSONObject(item.toWatchMap(lang)))
        }

        val workoutsArr = JSONArray()
        for (plan in plans.take(15)) {
            val wMap = plan.toWatchMap()
            val wJson = JSONObject()
            wJson.put("id", wMap["id"])
            wJson.put("title", wMap["title"])
            wJson.put("warmupSec", wMap["warmupSec"])
            wJson.put("cooldownSec", wMap["cooldownSec"])
            wJson.put("transitionRestSec", wMap["transitionRestSec"])
            val exArr = JSONArray()
            for (ex in plan.exercises) {
                exArr.put(JSONObject(ex.toWatchMap()))
            }
            wJson.put("exercises", exArr)
            workoutsArr.put(wJson)
        }

        val root = JSONObject()
        root.put("version", 2)
        root.put("defaultRestSec", 90)
        root.put("transitionRestSec", 90)
        root.put("catalog", catalogArr)
        root.put("workouts", workoutsArr)
        if (!existingCode.isNullOrBlank()) root.put("code", existingCode.trim())
        if (!editToken.isNullOrBlank()) root.put("editToken", editToken.trim())
        return root
    }

    fun parseUploadResponse(body: String, statusCode: Int): Result<CloudSyncResult> {
        return try {
            val json = JSONObject(body)
            if (statusCode !in 200..299) {
                return Result.failure(IllegalStateException(json.optString("error", "HTTP $statusCode")))
            }
            val code = json.optString("code", "")
            if (code.isBlank()) {
                return Result.failure(IllegalStateException("Invalid response from Sync API"))
            }
            Result.success(
                CloudSyncResult(
                    code = code,
                    editToken = json.optString("editToken", ""),
                    byteSize = json.optInt("byteSize", 0),
                    workoutCount = json.optInt("workoutCount", 0),
                    watchUrl = json.optString("watchUrl", ""),
                    shareUrl = json.optString("shareUrl", ""),
                    updatedAt = json.optString("updatedAt", "")
                )
            )
        } catch (e: Exception) {
            Result.failure(e)
        }
    }

    fun uploadBundleBlocking(
        apiBaseUrl: String = DEFAULT_API_BASE_URL,
        plans: List<WorkoutPlan>,
        catalog: List<CatalogExercise>,
        lang: String = "en",
        existingCode: String? = null,
        editToken: String? = null
    ): Result<CloudSyncResult> {
        return try {
            val cleanBase = apiBaseUrl.trim().trimEnd('/')
            val url = URL("$cleanBase/v1/sync-bundle")
            val payload = buildUploadPayload(plans, catalog, lang, existingCode, editToken).toString()

            val conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 12_000
                readTimeout = 15_000
                doOutput = true
                setRequestProperty("Content-Type", "application/json; charset=utf-8")
                if (!editToken.isNullOrBlank()) {
                    setRequestProperty("X-Edit-Token", editToken.trim())
                }
            }

            OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use { writer ->
                writer.write(payload)
                writer.flush()
            }

            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val responseBody = if (stream != null) {
                BufferedReader(InputStreamReader(stream, Charsets.UTF_8)).use { it.readText() }
            } else {
                ""
            }
            conn.disconnect()
            parseUploadResponse(responseBody, code)
        } catch (e: Exception) {
            Result.failure(e)
        }
    }
}
