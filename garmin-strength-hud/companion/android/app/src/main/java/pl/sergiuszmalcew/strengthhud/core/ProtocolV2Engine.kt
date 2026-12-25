package pl.sergiuszmalcew.strengthhud.core

import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

sealed class SyncStatus {
    data object Idle : SyncStatus()
    data class Syncing(val current: Int, val total: Int) : SyncStatus()
    data class Completed(val planCount: Int) : SyncStatus()
    data class Failed(val reason: String) : SyncStatus()
}

data class WatchPongInfo(
    val appVer: String,
    val watchId: String = "",
    val planCount: Int,
    val pendingLogs: Int,
    val unit: String,
    val receivedAtMs: Long = System.currentTimeMillis()
)

interface ProtocolV2Transport {
    fun sendToWatch(payload: Map<String, Any>, callback: (Boolean) -> Unit)
}

interface ProtocolV2Listener {
    fun onSyncStatusChanged(status: SyncStatus)
    fun onPongReceived(pong: WatchPongInfo)
    fun onVoiceEventReceived(event: VoiceEventPayload)
    fun onWorkoutLogReceived(log: WorkoutLog)
}

/**
 * Half-Duplex Protocol v2 BLE Sync & Message Engine for Android.
 * Enforces strict single-flight transmit discipline to prevent Android Garmin Mobile SDK
 * cross-traffic ("IQ!" watch crash) collisions.
 */
class ProtocolV2Engine(
    private val ackTimeoutMs: Long = 5000L
) {
    companion object {
        const val PROTOCOL_VERSION = 2
        const val CATALOG_CHUNK_SIZE = 15
        const val MAX_RETRIES_PER_CHUNK = 3

        fun buildSyncChunks(
            plans: List<WorkoutPlan>,
            catalog: List<CatalogExercise>,
            unitPref: WeightUnitPref,
            lang: String,
            syncId: String = "s_${System.currentTimeMillis() / 1000}"
        ): List<Map<String, Any>> {
            val cappedCatalog = catalog.take(45)
            val catChunks = cappedCatalog.chunked(CATALOG_CHUNK_SIZE).map { slice ->
                slice.map { it.toWatchMap(lang) }
            }

            val chunks = mutableListOf<Map<String, Any>>()
            var seq = 0

            chunks.add(
                mapOf(
                    "v" to PROTOCOL_VERSION,
                    "type" to "sync_begin",
                    "syncId" to syncId,
                    "seq" to seq,
                    "planCount" to plans.size,
                    "catChunks" to catChunks.size,
                    "defaultRestSec" to 90,
                    "transitionRestSec" to 90,
                    "warmupSec" to 0,
                    "cooldownSec" to 0,
                    "unitPref" to unitPref.raw
                )
            )
            seq++

            for (plan in plans) {
                chunks.add(
                    mapOf(
                        "v" to PROTOCOL_VERSION,
                        "type" to "sync_plan",
                        "syncId" to syncId,
                        "seq" to seq,
                        "plan" to plan.toWatchMap()
                    )
                )
                seq++
            }

            catChunks.forEachIndexed { chunkIdx, items ->
                chunks.add(
                    mapOf(
                        "v" to PROTOCOL_VERSION,
                        "type" to "sync_catalog",
                        "syncId" to syncId,
                        "seq" to seq,
                        "chunkIdx" to chunkIdx,
                        "items" to items
                    )
                )
                seq++
            }

            chunks.add(
                mapOf(
                    "v" to PROTOCOL_VERSION,
                    "type" to "sync_end",
                    "syncId" to syncId,
                    "seq" to seq,
                    "planIds" to plans.map { it.id }
                )
            )

            return chunks
        }

        fun parseVoiceEvent(map: Map<*, *>): VoiceEventPayload? {
            val type = map["type"] as? String ?: ""
            if (type == "voice_prompt") {
                val text = map["text"] as? String ?: return null
                if (text.isBlank()) return null
                return VoiceEventPayload(
                    event = (map["event"] as? String) ?: "prompt",
                    timestamp = asLong(map["ts"]),
                    legacyText = text,
                    legacyLang = (map["lang"] as? String) ?: "ru-RU"
                )
            }
            val event = map["event"] as? String ?: return null
            if (event.isBlank()) return null
            return VoiceEventPayload(
                event = event,
                exName = (map["exName"] as? String) ?: "",
                nextEx = (map["nextEx"] as? String) ?: "",
                setNum = asInt(map["set"]),
                totalSets = asInt(map["sets"]),
                reps = asInt(map["reps"]),
                weightKg = asDouble(map["weightKg"]),
                bodyweight = asBool(map["bw"]),
                unit = (map["unit"] as? String) ?: "kg",
                restSec = asInt(map["restSec"]),
                targetSec = asInt(map["targetSec"]),
                isWarmup = asBool(map["isWarmup"]),
                isTimed = asBool(map["isTimed"]),
                toCooldown = asBool(map["toCooldown"]),
                totalVolumeKg = asDouble(map["totalVolKg"]),
                timestamp = asLong(map["ts"])
            )
        }

        fun parseWorkoutLog(map: Map<*, *>): WorkoutLog? {
            val logId = map["logId"] as? String ?: return null
            if (logId.isBlank()) return null

            val rawSets = map["sets"] as? List<*> ?: emptyList<Any>()
            val parsedSets = rawSets.mapNotNull { item ->
                val s = item as? Map<*, *> ?: return@mapNotNull null
                CompletedSetLog(
                    exerciseId = (s["exId"] as? String) ?: "",
                    exerciseName = (s["exName"] as? String) ?: "",
                    setNumber = asInt(s["set"], 1),
                    reps = asInt(s["reps"]),
                    weightKg = asDouble(s["w"]),
                    durationSec = asInt(s["dur"]),
                    restBeforeSec = asInt(s["rest"]),
                    bodyweight = asBool(s["bw"]),
                    isWarmup = asBool(s["wu"]),
                    timed = asBool(s["tm"])
                )
            }

            val totalSets = asInt(map["totalSets"])
            return WorkoutLog(
                id = logId,
                planId = (map["planId"] as? String) ?: "unknown",
                title = (map["title"] as? String) ?: "Workout",
                startedAtEpochSec = asLong(map["startedAt"], System.currentTimeMillis() / 1000),
                durationSec = asInt(map["durSec"]),
                totalSets = if (totalSets > 0) totalSets else parsedSets.size,
                totalReps = asInt(map["totalReps"]),
                totalVolumeKg = asDouble(map["totalVolKg"]),
                unit = (map["unit"] as? String) ?: "kg",
                sets = parsedSets
            )
        }

        fun exportV2ScheduleJson(
            plans: List<WorkoutPlan>,
            catalog: List<CatalogExercise>,
            lang: String = "en"
        ): String {
            val root = JSONObject()
            root.put("version", 2)
            root.put("defaultRestSec", 90)
            root.put("transitionRestSec", 90)
            root.put("warmupSec", 0)
            root.put("cooldownSec", 0)

            val catArr = JSONArray()
            for (c in catalog.take(35)) {
                catArr.put(mapToJson(c.toWatchMap(lang)))
            }
            root.put("catalog", catArr)

            val wArr = JSONArray()
            for (p in plans) {
                wArr.put(mapToJson(p.toWatchMap()))
            }
            root.put("workouts", wArr)
            return root.toString(2)
        }

        private fun mapToJson(map: Map<String, Any>): JSONObject {
            val obj = JSONObject()
            for ((k, v) in map) {
                when (v) {
                    is Map<*, *> -> {
                        @Suppress("UNCHECKED_CAST")
                        obj.put(k, mapToJson(v as Map<String, Any>))
                    }
                    is List<*> -> {
                        val arr = JSONArray()
                        for (item in v) {
                            if (item is Map<*, *>) {
                                @Suppress("UNCHECKED_CAST")
                                arr.put(mapToJson(item as Map<String, Any>))
                            } else {
                                arr.put(item)
                            }
                        }
                        obj.put(k, arr)
                    }
                    else -> obj.put(k, v)
                }
            }
            return obj
        }

        private fun asInt(v: Any?, fallback: Int = 0): Int = when (v) {
            is Int -> v
            is Number -> v.toInt()
            else -> fallback
        }

        private fun asLong(v: Any?, fallback: Long = 0L): Long = when (v) {
            is Long -> v
            is Number -> v.toLong()
            else -> fallback
        }

        private fun asDouble(v: Any?, fallback: Double = 0.0): Double = when (v) {
            is Double -> v
            is Number -> v.toDouble()
            else -> fallback
        }

        private fun asBool(v: Any?, fallback: Boolean = false): Boolean = when (v) {
            is Boolean -> v
            is Number -> v.toInt() != 0
            else -> fallback
        }
    }

    var transport: ProtocolV2Transport? = null
    var listener: ProtocolV2Listener? = null

    @Volatile
    var status: SyncStatus = SyncStatus.Idle
        private set

    private val lock = Any()
    private val scheduler = Executors.newSingleThreadScheduledExecutor()
    private var timeoutFuture: ScheduledFuture<*>? = null

    private var activeSyncId: String? = null
    private var pendingChunks: List<Map<String, Any>> = emptyList()
    private var currentSeq: Int = 0
    private var retryCount: Int = 0
    private var planCountInFlight: Int = 0

    // Strict sequential outbound queue to avoid Android Connect IQ BLE collisions
    private val txQueue = ArrayDeque<Pair<Map<String, Any>, (Boolean) -> Unit>>()
    private var txInFlight = false

    private fun updateStatus(next: SyncStatus) {
        status = next
        listener?.onSyncStatusChanged(next)
    }

    private fun enqueueSend(payload: Map<String, Any>, callback: (Boolean) -> Unit = {}) {
        synchronized(lock) {
            txQueue.addLast(payload to callback)
        }
        drainTxQueue()
    }

    private fun drainTxQueue() {
        val next: Pair<Map<String, Any>, (Boolean) -> Unit>
        synchronized(lock) {
            if (txInFlight || txQueue.isEmpty()) return
            txInFlight = true
            next = txQueue.removeFirst()
        }
        val t = transport
        if (t == null) {
            synchronized(lock) { txInFlight = false }
            next.second(false)
            drainTxQueue()
            return
        }
        t.sendToWatch(next.first) { ok ->
            synchronized(lock) { txInFlight = false }
            next.second(ok)
            drainTxQueue()
        }
    }

    // MARK: - Outbound Commands

    fun sendPing() {
        enqueueSend(
            mapOf(
                "v" to PROTOCOL_VERSION,
                "type" to "ping",
                "ts" to (System.currentTimeMillis() / 1000)
            )
        )
    }

    fun requestOfflineLogs() {
        enqueueSend(
            mapOf(
                "v" to PROTOCOL_VERSION,
                "type" to "request_logs",
                "ts" to (System.currentTimeMillis() / 1000)
            )
        )
    }

    fun sendLogAck(logId: String) {
        enqueueSend(
            mapOf(
                "v" to PROTOCOL_VERSION,
                "type" to "log_ack",
                "logId" to logId
            )
        )
    }

    fun startPlanSync(
        plans: List<WorkoutPlan>,
        catalog: List<CatalogExercise>,
        unitPref: WeightUnitPref,
        lang: String
    ) {
        if (plans.isEmpty()) {
            updateStatus(SyncStatus.Failed("No workouts to sync"))
            return
        }
        if (transport == null) {
            updateStatus(SyncStatus.Failed("Watch not connected"))
            return
        }

        cancelActiveSync()

        val syncId = "s_${System.currentTimeMillis() / 1000}_${(10..99).random()}"
        val chunks = buildSyncChunks(plans, catalog, unitPref, lang, syncId)

        synchronized(lock) {
            activeSyncId = syncId
            pendingChunks = chunks
            currentSeq = 0
            retryCount = 0
            planCountInFlight = plans.size
        }

        updateStatus(SyncStatus.Syncing(0, chunks.size))
        sendCurrentChunk()
    }

    fun cancelActiveSync() {
        synchronized(lock) {
            timeoutFuture?.cancel(false)
            timeoutFuture = null
            activeSyncId = null
            pendingChunks = emptyList()
            currentSeq = 0
            retryCount = 0
        }
    }

    private fun sendCurrentChunk() {
        val syncId: String
        val seq: Int
        val chunk: Map<String, Any>
        synchronized(lock) {
            syncId = activeSyncId ?: return
            seq = currentSeq
            if (seq >= pendingChunks.size) return
            chunk = pendingChunks[seq]
            timeoutFuture?.cancel(false)
            timeoutFuture = scheduler.schedule(
                { handleChunkFailure(syncId, seq, "Watch ACK timeout") },
                ackTimeoutMs,
                TimeUnit.MILLISECONDS
            )
        }

        enqueueSend(chunk) { ok ->
            if (!ok) {
                handleChunkFailure(syncId, seq, "BLE send error")
            }
        }
    }

    private fun handleChunkFailure(syncId: String, seq: Int, reason: String) {
        val shouldRetry: Boolean
        synchronized(lock) {
            if (activeSyncId != syncId || currentSeq != seq) return
            timeoutFuture?.cancel(false)
            if (retryCount < MAX_RETRIES_PER_CHUNK) {
                retryCount++
                shouldRetry = true
            } else {
                shouldRetry = false
            }
        }
        if (shouldRetry) {
            sendCurrentChunk()
        } else {
            cancelActiveSync()
            updateStatus(SyncStatus.Failed(reason))
        }
    }

    // MARK: - Inbound Message Router

    fun handleIncomingMessage(map: Map<*, *>) {
        when (map["type"] as? String) {
            "ack" -> handleAck(map)
            "pong" -> handlePong(map)
            "voice_event", "voice_prompt" -> {
                parseVoiceEvent(map)?.let { listener?.onVoiceEventReceived(it) }
            }
            "workout_log" -> {
                parseWorkoutLog(map)?.let { log ->
                    listener?.onWorkoutLogReceived(log)
                    sendLogAck(log.id)
                }
            }
        }
    }

    private fun handleAck(map: Map<*, *>) {
        val syncId = map["syncId"] as? String ?: ""
        val seq = asInt(map["seq"], -1)
        val ok = asBool(map["ok"], false)
        val err = (map["err"] as? String)?.ifBlank { "Watch ACK error" } ?: "Watch ACK error"

        val nextStep: Int // -1 = ignore, 0 = fail, 1 = next chunk, 2 = completed
        var totalChunks = 0
        var completedPlanCount = 0
        var curAfter = 0

        synchronized(lock) {
            if (activeSyncId != syncId || currentSeq != seq) {
                nextStep = -1
            } else {
                timeoutFuture?.cancel(false)
                if (!ok) {
                    nextStep = 0
                } else {
                    retryCount = 0
                    currentSeq++
                    curAfter = currentSeq
                    totalChunks = pendingChunks.size
                    if (currentSeq >= pendingChunks.size) {
                        completedPlanCount = planCountInFlight
                        nextStep = 2
                    } else {
                        nextStep = 1
                    }
                }
            }
        }

        when (nextStep) {
            0 -> handleChunkFailure(syncId, seq, err)
            1 -> {
                updateStatus(SyncStatus.Syncing(curAfter, totalChunks))
                sendCurrentChunk()
            }
            2 -> {
                cancelActiveSync()
                updateStatus(SyncStatus.Completed(completedPlanCount))
            }
        }
    }

    private fun handlePong(map: Map<*, *>) {
        val pong = WatchPongInfo(
            appVer = (map["appVer"] as? String) ?: "2.0.0",
            watchId = (map["watchId"] as? String) ?: "",
            planCount = asInt(map["planCount"]),
            pendingLogs = asInt(map["pendingLogs"]),
            unit = (map["unit"] as? String) ?: "kg"
        )
        listener?.onPongReceived(pong)
        if (pong.pendingLogs > 0 && activeSyncId == null) {
            requestOfflineLogs()
        }
    }

    fun shutdown() {
        cancelActiveSync()
        scheduler.shutdownNow()
    }
}
