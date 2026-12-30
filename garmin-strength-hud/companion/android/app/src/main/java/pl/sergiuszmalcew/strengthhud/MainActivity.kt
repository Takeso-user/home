package pl.sergiuszmalcew.strengthhud

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.FitnessCenter
import androidx.compose.material.icons.filled.ShowChart
import androidx.compose.material.icons.filled.Watch
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.core.content.ContextCompat
import pl.sergiuszmalcew.strengthhud.core.CloudSyncClient
import pl.sergiuszmalcew.strengthhud.core.WorkoutPlan
import pl.sergiuszmalcew.strengthhud.service.AppRepository
import pl.sergiuszmalcew.strengthhud.service.GarminCompanionService
import pl.sergiuszmalcew.strengthhud.ui.HistoryScreen
import pl.sergiuszmalcew.strengthhud.ui.WatchVoiceScreen
import pl.sergiuszmalcew.strengthhud.ui.WorkoutEditorScreen
import pl.sergiuszmalcew.strengthhud.ui.WorkoutsScreen

private val StrengthDarkColors = darkColorScheme(
    primary = Color(0xFF00BBFF),
    secondary = Color(0xFF00DD66),
    tertiary = Color(0xFFFFAA00),
    background = Color(0xFF0A0C0F),
    surface = Color(0xFF14181F),
    onBackground = Color.White,
    onSurface = Color.White
)

class MainActivity : ComponentActivity() {

    private val permLauncher = registerForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions()
    ) {
        startCompanionService()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val store = AppRepository.getStore(this)
        handleIncomingIntent(intent)
        requestPermissionsAndStart()

        setContent {
            MaterialTheme(colorScheme = StrengthDarkColors) {
                StrengthHudAppRoot(store = store)
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIncomingIntent(intent)
    }

    private fun handleIncomingIntent(intent: Intent?) {
        if (intent == null) return
        val action = intent.action

        // 1. Check Watch Pairing deep link first
        val uriStr = intent.data?.toString()
        if (uriStr != null) {
            val code = CloudSyncClient.extractPairCode(uriStr)
            if (code != null) {
                AppRepository.updateState { it.copy(pendingPairCode = code) }
                return
            }
        }

        // 2. Open In / Share JSON or .FIT from Google Drive, Files, or Telegram
        if (action == Intent.ACTION_VIEW && intent.data != null) {
            val scheme = intent.data?.scheme
            if (scheme == "content" || scheme == "file") {
                AppRepository.updateState { it.copy(pendingImportUri = intent.data.toString()) }
            }
        } else if (action == Intent.ACTION_SEND) {
            @Suppress("DEPRECATION")
            val streamUri = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            val extraText = intent.getStringExtra(Intent.EXTRA_TEXT)
            if (streamUri != null) {
                AppRepository.updateState { it.copy(pendingImportUri = streamUri.toString()) }
            } else if (!extraText.isNullOrBlank()) {
                AppRepository.updateState { it.copy(pendingImportText = extraText) }
            }
        }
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
            permLauncher.launch(needed.toTypedArray())
        } else {
            startCompanionService()
        }
    }

    private fun startCompanionService() {
        try {
            startForegroundService(Intent(this, GarminCompanionService::class.java))
        } catch (_: Exception) {
        }
    }
}

@Composable
private fun StrengthHudAppRoot(store: pl.sergiuszmalcew.strengthhud.core.WorkoutStore) {
    val uiState by AppRepository.state.collectAsState()
    var selectedTab by remember { mutableIntStateOf(0) }
    var editingPlan by remember { mutableStateOf<WorkoutPlan?>(null) }

    if (!uiState.pendingPairCode.isNullOrBlank() && selectedTab != 2) {
        selectedTab = 2
    } else if ((!uiState.pendingImportUri.isNullOrBlank() || !uiState.pendingImportText.isNullOrBlank()) && selectedTab != 0) {
        selectedTab = 0
    }

    if (editingPlan != null) {
        WorkoutEditorScreen(
            initialPlan = editingPlan!!,
            store = store,
            onDismiss = { editingPlan = null },
            onSave = { updated ->
                store.updatePlan(updated)
                editingPlan = null
            }
        )
        return
    }

    Scaffold(
        bottomBar = {
            NavigationBar {
                NavigationBarItem(
                    selected = selectedTab == 0,
                    onClick = { selectedTab = 0 },
                    icon = { Icon(Icons.Default.FitnessCenter, contentDescription = null) },
                    label = { Text(stringResource(R.string.tab_workouts)) }
                )
                NavigationBarItem(
                    selected = selectedTab == 1,
                    onClick = { selectedTab = 1 },
                    icon = { Icon(Icons.Default.ShowChart, contentDescription = null) },
                    label = { Text(stringResource(R.string.tab_history)) }
                )
                NavigationBarItem(
                    selected = selectedTab == 2,
                    onClick = { selectedTab = 2 },
                    icon = { Icon(Icons.Default.Watch, contentDescription = null) },
                    label = { Text(stringResource(R.string.tab_watch)) }
                )
            }
        }
    ) { padding ->
        Box(modifier = Modifier.padding(padding)) {
            when (selectedTab) {
                0 -> WorkoutsScreen(
                    store = store,
                    uiState = uiState,
                    onEditPlan = { editingPlan = it }
                )
                1 -> HistoryScreen(store = store, storeVersion = uiState.storeVersion)
                2 -> WatchVoiceScreen(store = store, uiState = uiState)
            }
        }
    }
}
