package pl.sergiuszmalcew.strengthhud.ui

import android.content.Intent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.clickable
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Download
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Sync
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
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
import pl.sergiuszmalcew.strengthhud.core.BuiltInCatalog
import pl.sergiuszmalcew.strengthhud.core.ProtocolV2Engine
import pl.sergiuszmalcew.strengthhud.core.SyncStatus
import pl.sergiuszmalcew.strengthhud.core.WorkoutImporter
import pl.sergiuszmalcew.strengthhud.core.WorkoutPlan
import pl.sergiuszmalcew.strengthhud.core.WorkoutStore
import pl.sergiuszmalcew.strengthhud.service.CompanionUiState
import pl.sergiuszmalcew.strengthhud.service.GarminCompanionService

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WorkoutsScreen(
    store: WorkoutStore,
    uiState: CompanionUiState,
    onEditPlan: (WorkoutPlan) -> Unit
) {
    val context = LocalContext.current
    val lang = store.appLanguage.resolvedCode()
    // Observe storeVersion so recomposition fires on CRUD
    val plans = remember(uiState.storeVersion) { store.plans.toList() }

    var showGallery by remember { mutableStateOf(false) }
    var showImport by remember { mutableStateOf(false) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.tab_workouts)) },
                actions = {
                    IconButton(onClick = { showImport = true }) {
                        Icon(Icons.Default.Download, contentDescription = stringResource(R.string.workouts_import))
                    }
                    IconButton(onClick = {
                        val json = ProtocolV2Engine.exportV2ScheduleJson(plans, store.allCatalogExercises, lang)
                        val shareIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "application/json"
                            putExtra(Intent.EXTRA_SUBJECT, "Strength HUD Schedule")
                            putExtra(Intent.EXTRA_TEXT, json)
                        }
                        context.startActivity(Intent.createChooser(shareIntent, "Export JSON"))
                    }) {
                        Icon(Icons.Default.Share, contentDescription = stringResource(R.string.workouts_export_json))
                    }
                    IconButton(
                        onClick = { GarminCompanionService.activeInstance?.syncPlansToWatch() },
                        enabled = plans.isNotEmpty()
                    ) {
                        Icon(Icons.Default.Sync, contentDescription = stringResource(R.string.workouts_sync_now), tint = Color(0xFF00DD66))
                    }
                }
            )
        },
        floatingActionButton = {
            FloatingActionButton(
                onClick = { onEditPlan(WorkoutPlan(title = context.getString(R.string.workouts_new))) }
            ) {
                Icon(Icons.Default.Add, contentDescription = stringResource(R.string.workouts_new))
            }
        }
    ) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                SyncStatusBanner(uiState.syncStatus)
            }

            if (plans.isEmpty()) {
                item {
                    Text(
                        text = stringResource(R.string.workouts_empty),
                        color = Color.Gray,
                        modifier = Modifier.padding(vertical = 24.dp)
                    )
                }
            } else {
                items(plans, key = { it.id }) { plan ->
                    WorkoutPlanCard(
                        plan = plan,
                        onClick = { onEditPlan(plan) },
                        onDuplicate = { store.duplicatePlan(plan) },
                        onDelete = { store.deletePlan(plan.id) }
                    )
                }
            }

            item {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    OutlinedButton(
                        onClick = { showGallery = true },
                        modifier = Modifier.weight(1f)
                    ) {
                        Text(stringResource(R.string.workouts_templates))
                    }
                    OutlinedButton(
                        onClick = { showImport = true },
                        modifier = Modifier.weight(1f)
                    ) {
                        Text(stringResource(R.string.workouts_import))
                    }
                }
                Spacer(Modifier.height(72.dp))
            }
        }
    }

    if (showGallery) {
        TemplateGalleryDialog(
            lang = lang,
            onAdd = { tpl ->
                store.addPlan(tpl.copy(id = "${tpl.id}_${(100..999).random()}"))
                showGallery = false
            },
            onDismiss = { showGallery = false }
        )
    }

    if (showImport) {
        ImportWorkoutDialog(
            store = store,
            onDismiss = { showImport = false }
        )
    }
}

@Composable
private fun SyncStatusBanner(status: SyncStatus) {
    when (status) {
        is SyncStatus.Syncing -> {
            Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF162533))) {
                Column(Modifier.fillMaxWidth().padding(12.dp)) {
                    Text("Syncing ${status.current} / ${status.total}...", color = Color(0xFF00BBFF), fontWeight = FontWeight.Bold)
                    Spacer(Modifier.height(6.dp))
                    LinearProgressIndicator(
                        progress = { status.current.toFloat() / status.total.coerceAtLeast(1).toFloat() },
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            }
        }
        is SyncStatus.Completed -> {
            Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF132A1C))) {
                Text(
                    text = "Synced ${status.planCount} workouts to Garmin watch!",
                    color = Color(0xFF00DD66),
                    modifier = Modifier.fillMaxWidth().padding(12.dp)
                )
            }
        }
        is SyncStatus.Failed -> {
            Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF331D14))) {
                Text(
                    text = status.reason,
                    color = Color(0xFFFFAA00),
                    modifier = Modifier.fillMaxWidth().padding(12.dp)
                )
            }
        }
        SyncStatus.Idle -> {}
    }
}

@Composable
private fun WorkoutPlanCard(
    plan: WorkoutPlan,
    onClick: () -> Unit,
    onDuplicate: () -> Unit,
    onDelete: () -> Unit
) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
    ) {
        Column(Modifier.padding(14.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(plan.title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Text(
                        text = "${plan.exercises.size} ex · ~${plan.estimatedMinutes} min",
                        style = MaterialTheme.typography.bodySmall,
                        color = Color(0xFF00BBFF)
                    )
                }
                IconButton(onClick = onDuplicate) {
                    Icon(Icons.Default.ContentCopy, contentDescription = stringResource(R.string.workouts_duplicate))
                }
                IconButton(onClick = onDelete) {
                    Icon(Icons.Default.Delete, contentDescription = stringResource(R.string.workouts_delete), tint = Color(0xFFFF5555))
                }
            }
            if (plan.exercises.isNotEmpty()) {
                Text(
                    text = plan.exercises.take(3).joinToString(" · ") { it.name },
                    style = MaterialTheme.typography.bodySmall,
                    color = Color.Gray,
                    maxLines = 1
                )
            }
        }
    }
}

@Composable
private fun TemplateGalleryDialog(
    lang: String,
    onAdd: (WorkoutPlan) -> Unit,
    onDismiss: () -> Unit
) {
    val templates = remember(lang) {
        BuiltInCatalog.starterPlans(lang) + BuiltInCatalog.extraGalleryTemplates(lang)
    }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.workouts_templates)) },
        text = {
            LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                items(templates, key = { it.id }) { tpl ->
                    Card(
                        modifier = Modifier.fillMaxWidth().clickable { onAdd(tpl) }
                    ) {
                        Column(Modifier.padding(10.dp)) {
                            Text(tpl.title, fontWeight = FontWeight.Bold)
                            Text(
                                tpl.exercises.joinToString(", ") { it.name },
                                style = MaterialTheme.typography.bodySmall,
                                color = Color.Gray,
                                maxLines = 2
                            )
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.editor_cancel)) }
        }
    )
}

@Composable
private fun ImportWorkoutDialog(
    store: WorkoutStore,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    var rawText by remember {
        mutableStateOf("Upper Strength\nBench Press 4x10 60kg\nLat Pulldown 4x12 50kg\nA1. Lateral Raise 3x15 8kg\nA2. Triceps Pushdown 3x15 25kg\nPlank 3x60s")
    }
    var preview by remember { mutableStateOf<List<WorkoutPlan>>(emptyList()) }
    var errorMsg by remember { mutableStateOf<String?>(null) }

    val fileLauncher = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        try {
            val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                ?: throw WorkoutImporter.ImportException("Could not read file")
            val isFit = bytes.size >= 12 &&
                bytes[8].toInt() == 0x2E && bytes[9].toInt() == 0x46 && bytes[10].toInt() == 0x49 && bytes[11].toInt() == 0x54
            preview = if (isFit) {
                listOf(WorkoutImporter.parseFitWorkout(bytes))
            } else {
                WorkoutImporter.parseJsonBundle(String(bytes, Charsets.UTF_8))
            }
            errorMsg = null
        } catch (e: Exception) {
            errorMsg = e.message
            preview = emptyList()
        }
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.import_title)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = rawText,
                    onValueChange = { rawText = it },
                    modifier = Modifier.fillMaxWidth().height(130.dp),
                    textStyle = MaterialTheme.typography.bodySmall
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(
                        onClick = {
                            try {
                                preview = listOf(WorkoutImporter.parseText(rawText))
                                errorMsg = null
                            } catch (e: Exception) {
                                errorMsg = e.message
                                preview = emptyList()
                            }
                        },
                        modifier = Modifier.weight(1f)
                    ) { Text(stringResource(R.string.import_parse)) }

                    OutlinedButton(
                        onClick = { fileLauncher.launch(arrayOf("*/*")) },
                        modifier = Modifier.weight(1f)
                    ) { Text(".FIT / JSON") }
                }

                errorMsg?.let { Text(it, color = Color(0xFFFF5555), style = MaterialTheme.typography.bodySmall) }

                if (preview.isNotEmpty()) {
                    Text(
                        "${preview.size} plan(s), ${preview.sumOf { it.exercises.size }} exercises ready",
                        color = Color(0xFF00DD66),
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        },
        confirmButton = {
            Button(
                onClick = {
                    preview.forEach { store.addPlan(it) }
                    onDismiss()
                },
                enabled = preview.isNotEmpty()
            ) {
                Text(stringResource(R.string.import_add))
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.editor_cancel)) }
        }
    )
}
