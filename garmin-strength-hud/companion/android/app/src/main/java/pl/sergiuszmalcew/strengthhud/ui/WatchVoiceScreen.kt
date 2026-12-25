package pl.sergiuszmalcew.strengthhud.ui

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import pl.sergiuszmalcew.strengthhud.R
import pl.sergiuszmalcew.strengthhud.core.AppLanguage
import pl.sergiuszmalcew.strengthhud.core.CloudSyncClient
import pl.sergiuszmalcew.strengthhud.core.WeightUnitPref
import pl.sergiuszmalcew.strengthhud.core.WorkoutStore
import pl.sergiuszmalcew.strengthhud.service.AppRepository
import pl.sergiuszmalcew.strengthhud.service.CompanionUiState
import pl.sergiuszmalcew.strengthhud.service.GarminCompanionService
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.concurrent.thread

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WatchVoiceScreen(
    store: WorkoutStore,
    uiState: CompanionUiState
) {
    val context = LocalContext.current
    val powerManager = remember { context.getSystemService(PowerManager::class.java) }
    val ignoringBattery = powerManager?.isIgnoringBatteryOptimizations(context.packageName) == true
    val cloudPrefs = remember { context.getSharedPreferences("strength_hud_cloud_sync", Context.MODE_PRIVATE) }

    var voiceEnabled by remember { mutableStateOf(!(GarminCompanionService.activeSpeaker?.isMuted ?: false)) }
    var speechRate by remember { mutableFloatStateOf(GarminCompanionService.activeSpeaker?.speechRate ?: 1.05f) }
    var unitPref by remember(uiState.storeVersion) { mutableStateOf(store.unitPref) }
    var appLang by remember(uiState.storeVersion) { mutableStateOf(store.appLanguage) }
    var smartProg by remember(uiState.storeVersion) { mutableStateOf(store.smartProgressionEnabled) }

    var apiBaseUrl by remember {
        mutableStateOf(cloudPrefs.getString("api_base", CloudSyncClient.DEFAULT_API_BASE_URL) ?: CloudSyncClient.DEFAULT_API_BASE_URL)
    }
    var cloudCode by remember { mutableStateOf(cloudPrefs.getString("sync_code", "") ?: "") }
    var cloudEditToken by remember { mutableStateOf(cloudPrefs.getString("edit_token", "") ?: "") }
    var workspaceId by remember { mutableStateOf(cloudPrefs.getString("workspace_id", "") ?: "") }
    var workspaceToken by remember { mutableStateOf(cloudPrefs.getString("workspace_token", "") ?: "") }
    var pairedWatchId by remember { mutableStateOf(cloudPrefs.getString("paired_watch_id", "") ?: "") }
    var pairCodeInput by remember { mutableStateOf("") }
    var isUploadingCloud by remember { mutableStateOf(false) }
    var cloudStatus by remember { mutableStateOf("") }
    val copiedLabel = stringResource(R.string.watch_cloud_copied)

    LaunchedEffect(uiState.pendingPairCode) {
        val incoming = uiState.pendingPairCode
        if (!incoming.isNullOrBlank()) {
            pairCodeInput = incoming
            AppRepository.updateState { it.copy(pendingPairCode = null) }
        }
    }

    val timeFmt = remember { SimpleDateFormat("HH:mm:ss", Locale.getDefault()) }

    Scaffold(
        topBar = { TopAppBar(title = { Text(stringResource(R.string.tab_watch)) }) }
    ) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            // 1. Watch Connection & BLE Sync
            item {
                Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text(
                            text = uiState.statusText,
                            fontWeight = FontWeight.Bold,
                            color = if (uiState.isConnected) Color(0xFF00DD66) else Color(0xFFFFAA00)
                        )
                        uiState.lastPong?.let { pong ->
                            Text(
                                "Watch v${pong.appVer} · ${pong.planCount} plans · ${pong.pendingLogs} pending logs",
                                style = MaterialTheme.typography.bodySmall,
                                color = Color.Gray
                            )
                        }
                        Button(
                            onClick = { GarminCompanionService.activeInstance?.syncPlansToWatch() },
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(stringResource(R.string.workouts_sync_now))
                        }
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            OutlinedButton(
                                onClick = { GarminCompanionService.activeInstance?.pingWatch() },
                                modifier = Modifier.weight(1f)
                            ) { Text(stringResource(R.string.watch_ping)) }

                            OutlinedButton(
                                onClick = { GarminCompanionService.activeInstance?.requestOfflineLogs() },
                                modifier = Modifier.weight(1f)
                            ) { Text(stringResource(R.string.watch_pull_logs)) }
                        }
                    }
                }
            }

            // 1b. Cloud Sync Code Fallback (Railway Sync API)
            item {
                Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(stringResource(R.string.watch_cloud_section), fontWeight = FontWeight.Bold)
                        Text(
                            stringResource(R.string.watch_cloud_desc),
                            style = MaterialTheme.typography.bodySmall,
                            color = Color.Gray
                        )
                        OutlinedTextField(
                            value = apiBaseUrl,
                            onValueChange = {
                                apiBaseUrl = it
                                cloudPrefs.edit().putString("api_base", it).apply()
                            },
                            singleLine = true,
                            modifier = Modifier.fillMaxWidth()
                        )
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                            OutlinedTextField(
                                value = pairCodeInput,
                                onValueChange = { pairCodeInput = it.uppercase(Locale.US).take(7) },
                                placeholder = { Text("K7M-2P9") },
                                singleLine = true,
                                modifier = Modifier.weight(1f)
                            )
                            Button(
                                onClick = {
                                    if (isUploadingCloud || pairCodeInput.trim().length < 6) return@Button
                                    isUploadingCloud = true
                                    cloudStatus = ""
                                    val baseSnap = apiBaseUrl
                                    val codeSnap = pairCodeInput
                                    val wsSnap = workspaceId.ifBlank { null }
                                    val wsTokSnap = workspaceToken.ifBlank { null }
                                    val plansSnap = store.plans.toList()
                                    val catSnap = store.allCatalogExercises
                                    val langSnap = store.appLanguage.resolvedCode()

                                    thread(name = "StrengthHudPair") {
                                        val claim = CloudSyncClient.claimWatchPairingBlocking(
                                            apiBaseUrl = baseSnap,
                                            pairCode = codeSnap,
                                            workspaceId = wsSnap,
                                            editToken = wsTokSnap
                                        )
                                        var count = plansSnap.size
                                        claim.onSuccess { res ->
                                            if (plansSnap.isNotEmpty()) {
                                                CloudSyncClient.pushWorkspacePlansBlocking(
                                                    apiBaseUrl = baseSnap,
                                                    workspaceId = res.workspaceId,
                                                    editToken = res.editToken,
                                                    plans = plansSnap,
                                                    catalog = catSnap,
                                                    lang = langSnap
                                                ).onSuccess { count = it }
                                            }
                                        }
                                        Handler(Looper.getMainLooper()).post {
                                            isUploadingCloud = false
                                            claim.onSuccess { res ->
                                                workspaceId = res.workspaceId
                                                workspaceToken = res.editToken
                                                pairedWatchId = res.watchId
                                                pairCodeInput = ""
                                                cloudPrefs.edit()
                                                    .putString("workspace_id", res.workspaceId)
                                                    .putString("workspace_token", res.editToken)
                                                    .putString("paired_watch_id", res.watchId)
                                                    .apply()
                                                cloudStatus = "Paired · $count plans synced"
                                            }.onFailure { err ->
                                                cloudStatus = err.message ?: "Pairing failed"
                                            }
                                        }
                                    }
                                },
                                enabled = !isUploadingCloud && pairCodeInput.trim().length >= 6
                            ) { Text(stringResource(R.string.watch_pair_btn)) }
                        }

                        val bleWatchId = uiState.lastPong?.watchId.orEmpty()
                        if (bleWatchId.isNotBlank() && pairedWatchId != bleWatchId) {
                            OutlinedButton(
                                onClick = {
                                    if (isUploadingCloud) return@OutlinedButton
                                    isUploadingCloud = true
                                    val baseSnap = apiBaseUrl
                                    val wsSnap = workspaceId.ifBlank { null }
                                    val wsTokSnap = workspaceToken.ifBlank { null }
                                    val plansSnap = store.plans.toList()
                                    val catSnap = store.allCatalogExercises
                                    val langSnap = store.appLanguage.resolvedCode()
                                    thread(name = "StrengthHudBlePair") {
                                        val claim = CloudSyncClient.claimWatchPairingBlocking(
                                            apiBaseUrl = baseSnap,
                                            watchId = bleWatchId,
                                            workspaceId = wsSnap,
                                            editToken = wsTokSnap
                                        )
                                        claim.onSuccess { res ->
                                            if (plansSnap.isNotEmpty()) {
                                                CloudSyncClient.pushWorkspacePlansBlocking(
                                                    baseSnap, res.workspaceId, res.editToken, plansSnap, catSnap, langSnap
                                                )
                                            }
                                        }
                                        Handler(Looper.getMainLooper()).post {
                                            isUploadingCloud = false
                                            claim.onSuccess { res ->
                                                workspaceId = res.workspaceId
                                                workspaceToken = res.editToken
                                                pairedWatchId = res.watchId
                                                cloudPrefs.edit()
                                                    .putString("workspace_id", res.workspaceId)
                                                    .putString("workspace_token", res.editToken)
                                                    .putString("paired_watch_id", res.watchId)
                                                    .apply()
                                                cloudStatus = "Paired via BLE"
                                            }.onFailure { err ->
                                                cloudStatus = err.message ?: "Pairing failed"
                                            }
                                        }
                                    }
                                },
                                modifier = Modifier.fillMaxWidth()
                            ) { Text(stringResource(R.string.watch_pair_ble_auto)) }
                        }

                        if (pairedWatchId.isNotBlank()) {
                            Text(
                                text = "${stringResource(R.string.watch_pair_linked)} (${pairedWatchId.take(8)}…)",
                                style = MaterialTheme.typography.bodySmall,
                                color = Color(0xFF00DD66),
                                fontWeight = FontWeight.Bold
                            )
                        }
                        OutlinedButton(
                            onClick = {
                                if (isUploadingCloud || store.plans.isEmpty()) return@OutlinedButton
                                isUploadingCloud = true
                                cloudStatus = ""
                                val plansSnap = store.plans.toList()
                                val catalogSnap = store.allCatalogExercises
                                val langSnap = store.appLanguage.resolvedCode()
                                val baseSnap = apiBaseUrl
                                val codeSnap = cloudCode.ifBlank { null }
                                val tokenSnap = cloudEditToken.ifBlank { null }

                                thread(name = "StrengthHudCloudSync") {
                                    val result = CloudSyncClient.uploadBundleBlocking(
                                        apiBaseUrl = baseSnap,
                                        plans = plansSnap,
                                        catalog = catalogSnap,
                                        lang = langSnap,
                                        existingCode = codeSnap,
                                        editToken = tokenSnap
                                    )
                                    Handler(Looper.getMainLooper()).post {
                                        isUploadingCloud = false
                                        result.onSuccess { res ->
                                            cloudCode = res.code
                                            cloudEditToken = res.editToken
                                            cloudPrefs.edit()
                                                .putString("sync_code", res.code)
                                                .putString("edit_token", res.editToken)
                                                .apply()
                                            cloudStatus = "${res.workoutCount} plans · ${res.byteSize} B"
                                        }.onFailure { err ->
                                            cloudStatus = err.message ?: "Upload failed"
                                        }
                                    }
                                }
                            },
                            enabled = !isUploadingCloud && store.plans.isNotEmpty(),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(stringResource(R.string.watch_cloud_generate))
                        }
                        if (cloudCode.isNotBlank()) {
                            Row(
                                Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column {
                                    Text(
                                        stringResource(R.string.watch_cloud_code_label),
                                        style = MaterialTheme.typography.labelSmall,
                                        color = Color.Gray
                                    )
                                    Text(
                                        cloudCode,
                                        style = MaterialTheme.typography.titleLarge,
                                        fontFamily = FontFamily.Monospace,
                                        fontWeight = FontWeight.Bold,
                                        color = Color(0xFF00DD66)
                                    )
                                }
                                OutlinedButton(
                                    onClick = {
                                        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                                        cm.setPrimaryClip(ClipData.newPlainText("Sync Code", cloudCode))
                                        cloudStatus = copiedLabel
                                    }
                                ) { Text(stringResource(R.string.watch_cloud_copy)) }
                            }
                        }
                        if (cloudStatus.isNotBlank()) {
                            Text(cloudStatus, style = MaterialTheme.typography.bodySmall, color = Color.LightGray)
                        }
                    }
                }
            }

            // 2. Battery Optimization Wizard (crucial on Samsung/Xiaomi/Pixel for background BLE!)
            if (!ignoringBattery) {
                item {
                    Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF2D2212))) {
                        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text(stringResource(R.string.watch_battery_title), fontWeight = FontWeight.Bold, color = Color(0xFFFFAA00))
                            Text(stringResource(R.string.watch_battery_desc), style = MaterialTheme.typography.bodySmall, color = Color.LightGray)
                            OutlinedButton(
                                onClick = {
                                    val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                        data = Uri.parse("package:${context.packageName}")
                                    }
                                    context.startActivity(intent)
                                }
                            ) { Text(stringResource(R.string.watch_battery_btn)) }
                        }
                    }
                }
            }

            // 3. Voice Coach 2.0
            item {
                Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(stringResource(R.string.watch_voice_section), fontWeight = FontWeight.Bold)
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                            Text(stringResource(R.string.watch_voice_enable))
                            Switch(
                                checked = voiceEnabled,
                                onCheckedChange = {
                                    voiceEnabled = it
                                    GarminCompanionService.activeSpeaker?.isMuted = !it
                                }
                            )
                        }
                        Text("${stringResource(R.string.watch_voice_rate)}: ${String.format(Locale.US, "%.2fx", speechRate)}", style = MaterialTheme.typography.bodySmall, color = Color.Gray)
                        Slider(
                            value = speechRate,
                            onValueChange = {
                                speechRate = it
                                GarminCompanionService.activeSpeaker?.updateSpeechRate(it)
                            },
                            valueRange = 0.8f..1.3f
                        )
                        OutlinedButton(
                            onClick = { GarminCompanionService.activeSpeaker?.speakSample(appLang, unitPref) },
                            modifier = Modifier.fillMaxWidth()
                        ) { Text(stringResource(R.string.watch_voice_test)) }
                    }
                }
            }

            // 4. Preferences (Units, Language, Smart Progression)
            item {
                Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text(stringResource(R.string.watch_prefs_section), fontWeight = FontWeight.Bold)
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            WeightUnitPref.entries.forEach { u ->
                                FilterChip(
                                    selected = unitPref == u,
                                    onClick = {
                                        unitPref = u
                                        store.unitPref = u
                                        store.save()
                                    },
                                    label = { Text(u.raw.uppercase(Locale.US)) }
                                )
                            }
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            AppLanguage.entries.forEach { l ->
                                FilterChip(
                                    selected = appLang == l,
                                    onClick = {
                                        appLang = l
                                        store.appLanguage = l
                                        store.save()
                                    },
                                    label = { Text(l.raw.uppercase(Locale.US)) }
                                )
                            }
                        }
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                            Text(stringResource(R.string.watch_smart_progression))
                            Switch(
                                checked = smartProg,
                                onCheckedChange = {
                                    smartProg = it
                                    store.smartProgressionEnabled = it
                                    store.save()
                                }
                            )
                        }
                    }
                }
            }

            // 5. Recent Watch BLE Event Log
            item {
                Text(stringResource(R.string.watch_live_log), style = MaterialTheme.typography.titleSmall, color = Color.Gray)
            }
            items(uiState.eventLog.take(20), key = { it.id }) { item ->
                Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(10.dp)) {
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text(item.event.uppercase(Locale.US), style = MaterialTheme.typography.labelSmall, color = Color(0xFF00BBFF))
                            Text(timeFmt.format(Date(item.timestampMs)), style = MaterialTheme.typography.labelSmall, color = Color.Gray)
                        }
                        Text(item.text, style = MaterialTheme.typography.bodySmall)
                    }
                }
            }
            item { Spacer(Modifier.height(24.dp)) }
        }
    }
}
