package pl.sergiuszmalcew.strengthhud.service

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.IBinder
import androidx.core.app.NotificationCompat
import com.garmin.android.connectiq.ConnectIQ
import com.garmin.android.connectiq.IQApp
import com.garmin.android.connectiq.IQDevice
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import pl.sergiuszmalcew.strengthhud.core.ProtocolV2Engine
import pl.sergiuszmalcew.strengthhud.core.ProtocolV2Listener
import pl.sergiuszmalcew.strengthhud.core.ProtocolV2Transport
import pl.sergiuszmalcew.strengthhud.core.SyncStatus
import pl.sergiuszmalcew.strengthhud.core.VoiceEventPayload
import pl.sergiuszmalcew.strengthhud.core.VoicePhraseBuilder
import pl.sergiuszmalcew.strengthhud.core.WatchPongInfo
import pl.sergiuszmalcew.strengthhud.core.WorkoutLog
import pl.sergiuszmalcew.strengthhud.core.WorkoutStore
import java.io.File

data class WatchEventLogItem(
    val id: String = java.util.UUID.randomUUID().toString(),
    val timestampMs: Long = System.currentTimeMillis(),
    val event: String,
    val text: String
)

data class CompanionUiState(
    val isConnected: Boolean = false,
    val statusText: String = "Waiting for Garmin watch...",
    val syncStatus: SyncStatus = SyncStatus.Idle,
    val lastPong: WatchPongInfo? = null,
    val lastProgressionNotice: String? = null,
    val pendingPairCode: String? = null,
    val pendingImportUri: String? = null,
    val pendingImportText: String? = null,
    val eventLog: List<WatchEventLogItem> = emptyList(),
    val storeVersion: Int = 0
)

/**
 * Shared singleton holding WorkoutStore and live CompanionUiState across Activity & ForegroundService.
 */
object AppRepository {
    @Volatile private var storeInstance: WorkoutStore? = null

    private val _state = MutableStateFlow(CompanionUiState())
    val state: StateFlow<CompanionUiState> = _state.asStateFlow()

    fun getStore(context: Context): WorkoutStore {
        return storeInstance ?: synchronized(this) {
            storeInstance ?: WorkoutStore(File(context.applicationContext.filesDir, "store_v2.json")).also { s ->
                s.onChanged = { notifyStoreChanged() }
                storeInstance = s
            }
        }
    }

    fun notifyStoreChanged() {
        _state.value = _state.value.copy(storeVersion = _state.value.storeVersion + 1)
    }

    fun updateState(transform: (CompanionUiState) -> CompanionUiState) {
        _state.value = transform(_state.value)
    }
}

class GarminCompanionService : Service(), ProtocolV2Transport, ProtocolV2Listener {

    companion object {
        const val WATCH_APP_UUID = "8e3f9a1c-4d2b-47e5-a16c-9b8f2e4d7c10"
        const val CHANNEL_ID = "strength_hud_voice"
        const val NOTIF_ID = 1001

        @Volatile var activeInstance: GarminCompanionService? = null
        @Volatile var activeSpeaker: VoiceSpeaker? = null
    }

    private var connectIQ: ConnectIQ? = null
    private var primaryDevice: IQDevice? = null
    private var watchApp: IQApp? = null
    private var speaker: VoiceSpeaker? = null
    private lateinit var store: WorkoutStore
    private val protocolEngine = ProtocolV2Engine(ackTimeoutMs = 5000L)
    private var lastVoiceDedupKey: String = ""

    override fun onCreate() {
        super.onCreate()
        activeInstance = this
        store = AppRepository.getStore(this)
        speaker = VoiceSpeaker(this)
        activeSpeaker = speaker

        protocolEngine.transport = this
        protocolEngine.listener = this

        startForeground(NOTIF_ID, buildNotification("Connecting to Garmin..."))
        initConnectIQ()
    }

    private fun initConnectIQ() {
        try {
            val ciq = ConnectIQ.getInstance(this, ConnectIQ.IQConnectType.WIRELESS)
            connectIQ = ciq
            ciq.initialize(this, true, object : ConnectIQ.ConnectIQListener {
                override fun onSdkReady() {
                    bindToDevices(ciq)
                }

                override fun onInitializeError(status: ConnectIQ.IQSdkErrorStatus?) {
                    updateConnectionState(false, "Garmin SDK error: $status")
                }

                override fun onSdkShutDown() {
                    updateConnectionState(false, "Garmin SDK stopped")
                }
            })
        } catch (e: Exception) {
            updateConnectionState(false, "Garmin Connect unavailable: ${e.message}")
        }
    }

    private fun bindToDevices(ciq: ConnectIQ) {
        try {
            val devices: List<IQDevice> = ciq.knownDevices ?: emptyList()
            if (devices.isEmpty()) {
                updateConnectionState(false, "No paired Garmin watch in Garmin Connect")
                return
            }

            val app = IQApp(WATCH_APP_UUID)
            watchApp = app
            primaryDevice = devices.first()

            for (device in devices) {
                ciq.registerForDeviceEvents(device) { dev, status ->
                    val connected = (status == IQDevice.IQDeviceStatus.CONNECTED)
                    val name = dev.friendlyName ?: "Garmin"
                    updateConnectionState(connected, if (connected) "Connected: $name" else "Waiting for $name")
                    if (connected) {
                        primaryDevice = dev
                        pingWatch()
                    }
                }

                ciq.registerForAppEvents(device, app) { _, _, messageData, status ->
                    if (status == ConnectIQ.IQMessageStatus.SUCCESS && messageData != null) {
                        for (raw in messageData) {
                            (raw as? Map<*, *>)?.let { protocolEngine.handleIncomingMessage(it) }
                        }
                    }
                }
            }

            val first = devices.first()
            val connected = ciq.getDeviceStatus(first) == IQDevice.IQDeviceStatus.CONNECTED
            val name = first.friendlyName ?: "Garmin"
            updateConnectionState(connected, if (connected) "Connected: $name" else "Waiting for $name")
            if (connected) {
                pingWatch()
            }
        } catch (e: Exception) {
            updateConnectionState(false, "Device bind error: ${e.message}")
        }
    }

    // MARK: - Public Actions for UI

    fun pingWatch() {
        protocolEngine.sendPing()
    }

    fun requestOfflineLogs() {
        protocolEngine.requestOfflineLogs()
    }

    fun syncPlansToWatch() {
        protocolEngine.startPlanSync(
            plans = store.plans.toList(),
            catalog = store.allCatalogExercises,
            unitPref = store.unitPref,
            lang = store.appLanguage.resolvedCode()
        )
    }

    // MARK: - ProtocolV2Transport

    override fun sendToWatch(payload: Map<String, Any>, callback: (Boolean) -> Unit) {
        val ciq = connectIQ
        val dev = primaryDevice
        val app = watchApp
        if (ciq == null || dev == null || app == null) {
            callback(false)
            return
        }
        try {
            ciq.sendMessage(dev, app, payload) { _, _, status ->
                callback(status == ConnectIQ.IQMessageStatus.SUCCESS)
            }
        } catch (_: Exception) {
            callback(false)
        }
    }

    // MARK: - ProtocolV2Listener

    override fun onSyncStatusChanged(status: SyncStatus) {
        AppRepository.updateState { it.copy(syncStatus = status) }
    }

    override fun onPongReceived(pong: WatchPongInfo) {
        AppRepository.updateState { st ->
            st.copy(
                lastPong = pong,
                eventLog = (listOf(
                    WatchEventLogItem(
                        event = "pong",
                        text = "v${pong.appVer} · ${pong.planCount} plans · ${pong.pendingLogs} pending logs"
                    )
                ) + st.eventLog).take(60)
            )
        }
    }

    override fun onVoiceEventReceived(event: VoiceEventPayload) {
        val dedup = "${event.event}_${event.timestamp}_${event.exName}_${event.setNum}"
        if (dedup == lastVoiceDedupKey) return
        lastVoiceDedupKey = dedup

        if (!store.voiceFilter.allows(event.event)) return

        val spoken = VoicePhraseBuilder.buildPhrase(event, store.appLanguage, store.unitPref)
        speaker?.speak(spoken.text, spoken.bcp47)

        AppRepository.updateState { st ->
            st.copy(
                eventLog = (listOf(WatchEventLogItem(event = event.event, text = spoken.text)) + st.eventLog).take(60)
            )
        }
    }

    override fun onWorkoutLogReceived(log: WorkoutLog) {
        val progressed = store.ingestWorkoutLog(log)
        val summary = "${log.title} · ${log.totalSets} sets · ${store.unitPref.formatVolume(log.totalVolumeKg)}"
        val notice = if (progressed.isNotEmpty()) {
            "+${if (store.unitPref.isImperial) "5 lb" else "2.5 kg"}: ${progressed.joinToString(", ")}"
        } else null

        AppRepository.updateState { st ->
            st.copy(
                lastProgressionNotice = notice ?: st.lastProgressionNotice,
                eventLog = (listOf(WatchEventLogItem(event = "workout_log", text = summary)) + st.eventLog).take(60)
            )
        }
    }

    // MARK: - Notification & Lifecycle

    private fun updateConnectionState(connected: Boolean, msg: String) {
        AppRepository.updateState { it.copy(isConnected = connected, statusText = msg) }
        val nm = getSystemService(NotificationManager::class.java)
        nm?.notify(NOTIF_ID, buildNotification(msg))
    }

    private fun buildNotification(text: String): Notification {
        val nm = getSystemService(NotificationManager::class.java)
        val channel = NotificationChannel(CHANNEL_ID, "Strength HUD", NotificationManager.IMPORTANCE_LOW)
        nm?.createNotificationChannel(channel)

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Strength HUD")
            .setContentText(text)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setOngoing(true)
            .build()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int = START_STICKY

    override fun onDestroy() {
        protocolEngine.shutdown()
        try {
            connectIQ?.shutdown(this)
        } catch (_: Exception) {
        }
        speaker?.shutdown()
        activeSpeaker = null
        activeInstance = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
