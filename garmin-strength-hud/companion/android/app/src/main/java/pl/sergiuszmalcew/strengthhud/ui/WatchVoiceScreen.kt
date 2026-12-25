package pl.sergiuszmalcew.strengthhud.ui

import android.content.Intent
import android.net.Uri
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
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import pl.sergiuszmalcew.strengthhud.R
import pl.sergiuszmalcew.strengthhud.core.AppLanguage
import pl.sergiuszmalcew.strengthhud.core.WeightUnitPref
import pl.sergiuszmalcew.strengthhud.core.WorkoutStore
import pl.sergiuszmalcew.strengthhud.service.CompanionUiState
import pl.sergiuszmalcew.strengthhud.service.GarminCompanionService
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WatchVoiceScreen(
    store: WorkoutStore,
    uiState: CompanionUiState
) {
    val context = LocalContext.current
    val powerManager = remember { context.getSystemService(PowerManager::class.java) }
    val ignoringBattery = powerManager?.isIgnoringBatteryOptimizations(context.packageName) == true

    var voiceEnabled by remember { mutableStateOf(!(GarminCompanionService.activeSpeaker?.isMuted ?: false)) }
    var speechRate by remember { mutableFloatStateOf(GarminCompanionService.activeSpeaker?.speechRate ?: 1.05f) }
    var unitPref by remember(uiState.storeVersion) { mutableStateOf(store.unitPref) }
    var appLang by remember(uiState.storeVersion) { mutableStateOf(store.appLanguage) }
    var smartProg by remember(uiState.storeVersion) { mutableStateOf(store.smartProgressionEnabled) }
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
