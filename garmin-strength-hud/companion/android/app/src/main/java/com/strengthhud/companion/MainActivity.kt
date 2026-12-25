package com.strengthhud.companion

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat

class MainActivity : AppCompatActivity() {

    private lateinit var statusView: TextView
    private lateinit var lastPromptView: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(48, 80, 48, 48)
        }

        val title = TextView(this).apply {
            text = "Strength HUD Voice (Android)"
            textSize = 22f
        }
        statusView = TextView(this).apply {
            text = GarminCompanionService.statusText
            textSize = 16f
            setPadding(0, 24, 0, 24)
        }
        lastPromptView = TextView(this).apply {
            text = "Запустите Strength HUD на часах Garmin"
            textSize = 15f
            setPadding(0, 0, 0, 32)
        }
        val testBtn = Button(this).apply {
            text = "Тест голоса в наушники"
            setOnClickListener {
                GarminCompanionService.activeSpeaker?.speak(
                    "Осталось 10 секунд. Готовься к подходу 2 из 4. Тяга верхнего блока 50 килограммов."
                )
            }
        }
        val stopBtn = Button(this).apply {
            text = "Остановить фоновый сервис"
            setOnClickListener {
                stopService(Intent(this@MainActivity, GarminCompanionService::class.java))
                statusView.text = "Сервис остановлен"
            }
        }

        root.addView(title)
        root.addView(statusView)
        root.addView(lastPromptView)
        root.addView(testBtn)
        root.addView(stopBtn)
        setContentView(root)

        GarminCompanionService.onStateChanged = {
            runOnUiThread {
                statusView.text = GarminCompanionService.statusText
                if (GarminCompanionService.lastPromptText.isNotEmpty()) {
                    lastPromptView.text = "Последняя фраза: ${GarminCompanionService.lastPromptText}"
                }
            }
        }

        requestPermissionsAndStart()
    }

    private fun requestPermissionsAndStart() {
        val needed = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED
        ) {
            needed.add(Manifest.permission.BLUETOOTH_CONNECT)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            needed.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        if (needed.isNotEmpty()) {
            ActivityCompat.requestPermissions(this, needed.toTypedArray(), 101)
        } else {
            startForegroundService(Intent(this, GarminCompanionService::class.java))
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        startForegroundService(Intent(this, GarminCompanionService::class.java))
    }

    override fun onDestroy() {
        GarminCompanionService.onStateChanged = null
        super.onDestroy()
    }
}
