package com.strengthhud.companion

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.os.IBinder
import androidx.core.app.NotificationCompat
import com.garmin.android.connectiq.ConnectIQ
import com.garmin.android.connectiq.IQApp
import com.garmin.android.connectiq.IQDevice

class GarminCompanionService : Service() {

    companion object {
        const val WATCH_APP_UUID = "8e3f9a1c-4d2b-47e5-a16c-9b8f2e4d7c10"
        const val CHANNEL_ID = "strength_hud_voice"
        const val NOTIF_ID = 1001

        @Volatile var statusText: String = "Ожидание подключения..."
        @Volatile var lastPromptText: String = ""
        @Volatile var onStateChanged: (() -> Unit)? = null
        @Volatile var activeSpeaker: VoiceSpeaker? = null
    }

    private var connectIQ: ConnectIQ? = null
    private var speaker: VoiceSpeaker? = null
    private var lastDedupKey: String = ""

    override fun onCreate() {
        super.onCreate()
        speaker = VoiceSpeaker(this)
        activeSpeaker = speaker
        startForeground(NOTIF_ID, buildNotification("Ожидание часов Garmin..."))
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
                    updateStatus("Ошибка Garmin SDK: $status")
                }

                override fun onSdkShutDown() {
                    updateStatus("Garmin SDK остановлен")
                }
            })
        } catch (e: Exception) {
            updateStatus("Нет Garmin Connect: ${e.message}")
        }
    }

    private fun bindToDevices(ciq: ConnectIQ) {
        try {
            val devices: List<IQDevice> = ciq.knownDevices ?: emptyList()
            if (devices.isEmpty()) {
                updateStatus("Нет сопряжённых часов в Garmin Connect")
                return
            }
            val watchApp = IQApp(WATCH_APP_UUID)
            for (device in devices) {
                ciq.registerForAppEvents(device, watchApp) { _, _, messageData, status ->
                    if (status == ConnectIQ.IQMessageStatus.SUCCESS && messageData != null) {
                        for (raw in messageData) {
                            handleWatchPayload(raw)
                        }
                    }
                }
            }
            val names = devices.joinToString(", ") { it.friendlyName ?: "Garmin" }
            updateStatus("Подключено: $names")
        } catch (e: Exception) {
            updateStatus("Ошибка подписки: ${e.message}")
        }
    }

    private fun handleWatchPayload(raw: Any?) {
        val map = raw as? Map<*, *> ?: return
        if (map["type"] != "voice_prompt") return
        val text = map["text"] as? String ?: return
        if (text.isBlank()) return

        val event = (map["event"] as? String) ?: "prompt"
        val lang = (map["lang"] as? String) ?: "ru-RU"
        val ts = (map["ts"] as? Number)?.toLong() ?: 0L
        val dedup = "${event}_${ts}_${text}"
        if (dedup == lastDedupKey) return
        lastDedupKey = dedup

        lastPromptText = text
        speaker?.speak(text, lang)
        onStateChanged?.invoke()
    }

    private fun updateStatus(msg: String) {
        statusText = msg
        val nm = getSystemService(NotificationManager::class.java)
        nm.notify(NOTIF_ID, buildNotification(msg))
        onStateChanged?.invoke()
    }

    private fun buildNotification(text: String): Notification {
        val nm = getSystemService(NotificationManager::class.java)
        val channel = NotificationChannel(CHANNEL_ID, "Strength HUD Voice", NotificationManager.IMPORTANCE_LOW)
        nm.createNotificationChannel(channel)

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Strength HUD Voice")
            .setContentText(text)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setOngoing(true)
            .build()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_STICKY
    }

    override fun onDestroy() {
        try {
            connectIQ?.shutdown(this)
        } catch (_: Exception) {
        }
        speaker?.shutdown()
        activeSpeaker = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
