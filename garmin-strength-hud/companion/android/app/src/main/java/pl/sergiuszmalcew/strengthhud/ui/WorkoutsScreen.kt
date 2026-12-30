package pl.sergiuszmalcew.strengthhud.ui

import android.content.Intent
import android.net.Uri
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.CloudDownload
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.ContentPaste
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Download
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Sync
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import pl.sergiuszmalcew.strengthhud.R
import pl.sergiuszmalcew.strengthhud.core.BuiltInCatalog
import pl.sergiuszmalcew.strengthhud.core.CatalogExercise
import pl.sergiuszmalcew.strengthhud.core.ExerciseMuscleDatabase
import pl.sergiuszmalcew.strengthhud.core.MuscleGroup
import pl.sergiuszmalcew.strengthhud.core.PlannedExercise
import pl.sergiuszmalcew.strengthhud.core.ProtocolV2Engine
import pl.sergiuszmalcew.strengthhud.core.SyncStatus
import pl.sergiuszmalcew.strengthhud.core.WorkoutImporter
import pl.sergiuszmalcew.strengthhud.core.WorkoutPlan
import pl.sergiuszmalcew.strengthhud.core.WorkoutStore
import pl.sergiuszmalcew.strengthhud.service.AppRepository
import pl.sergiuszmalcew.strengthhud.service.CompanionUiState
import pl.sergiuszmalcew.strengthhud.service.GarminCompanionService
import java.net.HttpURLConnection
import java.net.URL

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
    var incomingImportUri by remember { mutableStateOf<String?>(null) }
    var incomingImportText by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(uiState.pendingImportUri, uiState.pendingImportText) {
        if (!uiState.pendingImportUri.isNullOrBlank() || !uiState.pendingImportText.isNullOrBlank()) {
            incomingImportUri = uiState.pendingImportUri
            incomingImportText = uiState.pendingImportText
            AppRepository.updateState { it.copy(pendingImportUri = null, pendingImportText = null) }
            showImport = true
        }
    }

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
                val galleryCount = remember(lang) { BuiltInCatalog.galleryTemplates(lang).size }
                val catalogCount = store.allCatalogExercises.size
                Row(
                    modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    OutlinedButton(
                        onClick = { showGallery = true },
                        modifier = Modifier.weight(1.2f)
                    ) {
                        Text("${stringResource(R.string.workouts_templates)} ($galleryCount·$catalogCount)")
                    }
                    OutlinedButton(
                        onClick = {
                            incomingImportUri = null
                            incomingImportText = null
                            showImport = true
                        },
                        modifier = Modifier.weight(0.8f)
                    ) {
                        Text(stringResource(R.string.workouts_import))
                    }
                }
                Spacer(Modifier.height(72.dp))
            }
        }
    }

    if (showGallery) {
        UnifiedGalleryDialog(
            store = store,
            lang = lang,
            onAddPlan = { tpl ->
                store.addPlan(tpl.copy(id = "${tpl.id}_${(100..999).random()}"))
                showGallery = false
            },
            onDismiss = { showGallery = false }
        )
    }

    if (showImport) {
        ImportWorkoutDialog(
            store = store,
            initialUriString = incomingImportUri,
            initialSharedText = incomingImportText,
            onDismiss = {
                incomingImportUri = null
                incomingImportText = null
                showImport = false
            }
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

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun UnifiedGalleryDialog(
    store: WorkoutStore,
    lang: String,
    onAddPlan: (WorkoutPlan) -> Unit,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    var activeTab by remember { mutableIntStateOf(0) } // 0 = Programs, 1 = Exercises (102+)
    var searchQuery by remember { mutableStateOf("") }
    var selectedCategory by remember { mutableStateOf<BuiltInCatalog.TemplateCategory?>(null) }
    var selectedMuscle by remember { mutableStateOf<MuscleGroup?>(null) }
    var previewExercise by remember { mutableStateOf<CatalogExercise?>(null) }
    var addingExercise by remember { mutableStateOf<CatalogExercise?>(null) }

    val allTemplates = remember(lang) { BuiltInCatalog.galleryTemplates(lang) }
    val allExercises = remember(store.customExercises.size) { store.allCatalogExercises }

    val filteredTemplates = remember(allTemplates, searchQuery, selectedCategory) {
        val q = searchQuery.trim()
        allTemplates.filter { item ->
            (selectedCategory == null || item.category == selectedCategory) && (
                q.isEmpty() ||
                    item.plan.title.contains(q, ignoreCase = true) ||
                    item.category.localizedName(lang).contains(q, ignoreCase = true) ||
                    item.plan.exercises.any { it.name.contains(q, ignoreCase = true) }
            )
        }
    }

    val filteredExercises = remember(allExercises, searchQuery, selectedMuscle, lang) {
        val q = searchQuery.trim()
        allExercises.filter { ex ->
            (selectedMuscle == null || ex.group == selectedMuscle) && (
                q.isEmpty() ||
                    ex.localizedName(lang).contains(q, ignoreCase = true) ||
                    ex.name.contains(q, ignoreCase = true) ||
                    (ex.nameRu?.contains(q, ignoreCase = true) == true) ||
                    (ex.namePl?.contains(q, ignoreCase = true) == true) ||
                    ex.group.localizedName(lang).contains(q, ignoreCase = true)
            )
        }
    }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
            Scaffold(
                topBar = {
                    TopAppBar(
                        title = { Text(stringResource(R.string.workouts_templates)) },
                        navigationIcon = {
                            IconButton(onClick = onDismiss) {
                                Icon(Icons.Default.Close, contentDescription = stringResource(R.string.editor_cancel))
                            }
                        }
                    )
                }
            ) { padding ->
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(padding)
                ) {
                    TabRow(selectedTabIndex = activeTab) {
                        Tab(
                            selected = activeTab == 0,
                            onClick = { activeTab = 0 },
                            text = { Text("${stringResource(R.string.gallery_programs_tab)} (${allTemplates.size})") }
                        )
                        Tab(
                            selected = activeTab == 1,
                            onClick = { activeTab = 1 },
                            text = { Text("${stringResource(R.string.gallery_exercises_tab)} (${allExercises.size})") }
                        )
                    }

                    OutlinedTextField(
                        value = searchQuery,
                        onValueChange = { searchQuery = it },
                        placeholder = { Text(stringResource(R.string.gallery_search_programs)) },
                        leadingIcon = { Icon(Icons.Default.Search, contentDescription = null) },
                        trailingIcon = {
                            if (searchQuery.isNotEmpty()) {
                                IconButton(onClick = { searchQuery = "" }) {
                                    Icon(Icons.Default.Close, contentDescription = null)
                                }
                            }
                        },
                        singleLine = true,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp, vertical = 10.dp)
                    )

                    if (activeTab == 0) {
                        Row(
                            modifier = Modifier
                                .horizontalScroll(rememberScrollState())
                                .padding(horizontal = 16.dp),
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            FilterChip(
                                selected = selectedCategory == null,
                                onClick = { selectedCategory = null },
                                label = { Text("${stringResource(R.string.library_all)} (${allTemplates.size})") }
                            )
                            BuiltInCatalog.TemplateCategory.entries.forEach { cat ->
                                val cnt = allTemplates.count { it.category == cat }
                                FilterChip(
                                    selected = selectedCategory == cat,
                                    onClick = { selectedCategory = cat },
                                    label = { Text("${cat.localizedName(lang)} ($cnt)") }
                                )
                            }
                        }

                        Spacer(Modifier.height(6.dp))

                        val grouped = BuiltInCatalog.TemplateCategory.entries.mapNotNull { cat ->
                            val items = filteredTemplates.filter { it.category == cat }
                            if (items.isEmpty()) null else cat to items
                        }

                        LazyColumn(
                            modifier = Modifier
                                .fillMaxSize()
                                .padding(horizontal = 16.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            grouped.forEach { (cat, items) ->
                                item(key = "hdr_${cat.id}") {
                                    Text(
                                        text = "${cat.localizedName(lang)} · ${items.size}",
                                        style = MaterialTheme.typography.labelLarge,
                                        color = Color(0xFF00BBFF),
                                        modifier = Modifier.padding(top = 8.dp, bottom = 2.dp)
                                    )
                                }
                                items(items, key = { it.id }) { item ->
                                    val tpl = item.plan
                                    Card(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .clickable { onAddPlan(tpl) }
                                    ) {
                                        Row(
                                            modifier = Modifier.padding(12.dp),
                                            verticalAlignment = Alignment.CenterVertically
                                        ) {
                                            Column(Modifier.weight(1f)) {
                                                Text(tpl.title, fontWeight = FontWeight.Bold)
                                                Text(
                                                    text = "${tpl.exercises.size} ex · ~${tpl.estimatedMinutes} min",
                                                    style = MaterialTheme.typography.labelSmall,
                                                    color = Color(0xFF00BBFF)
                                                )
                                                Text(
                                                    tpl.exercises.joinToString(" · ") { it.name },
                                                    style = MaterialTheme.typography.bodySmall,
                                                    color = Color.Gray,
                                                    maxLines = 2
                                                )
                                            }
                                            IconButton(onClick = { onAddPlan(tpl) }) {
                                                Icon(Icons.Default.Add, contentDescription = null, tint = Color(0xFF00DD66))
                                            }
                                        }
                                    }
                                }
                            }
                            item { Spacer(Modifier.height(24.dp)) }
                        }
                    } else {
                        Row(
                            modifier = Modifier
                                .horizontalScroll(rememberScrollState())
                                .padding(horizontal = 16.dp),
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            FilterChip(
                                selected = selectedMuscle == null,
                                onClick = { selectedMuscle = null },
                                label = { Text("${stringResource(R.string.library_all)} (${allExercises.size})") }
                            )
                            MuscleGroup.entries.forEach { grp ->
                                val cnt = allExercises.count { it.group == grp }
                                FilterChip(
                                    selected = selectedMuscle == grp,
                                    onClick = { selectedMuscle = grp },
                                    label = { Text("${grp.localizedName(lang)} ($cnt)") }
                                )
                            }
                        }

                        Spacer(Modifier.height(6.dp))

                        val groupedEx = MuscleGroup.entries.mapNotNull { grp ->
                            val items = filteredExercises.filter { it.group == grp }
                            if (items.isEmpty()) null else grp to items
                        }

                        LazyColumn(
                            modifier = Modifier
                                .fillMaxSize()
                                .padding(horizontal = 16.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            groupedEx.forEach { (grp, items) ->
                                item(key = "mhdr_${grp.raw}") {
                                    Text(
                                        text = "${grp.localizedName(lang)} · ${items.size}",
                                        style = MaterialTheme.typography.labelLarge,
                                        color = Color(0xFF00BBFF),
                                        modifier = Modifier.padding(top = 8.dp, bottom = 2.dp)
                                    )
                                }
                                items(items, key = { it.id }) { ex ->
                                    Card(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .clickable { previewExercise = ex }
                                    ) {
                                        Row(
                                            modifier = Modifier.padding(8.dp),
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                                        ) {
                                            ExerciseThumbnail(exerciseId = ex.id, fallbackGroup = ex.group.raw, size = 48.dp)
                                            Column(Modifier.weight(1f)) {
                                                Text(ex.localizedName(lang), fontWeight = FontWeight.Medium)
                                                val meta = buildString {
                                                    append(ex.group.localizedName(lang))
                                                    if (ex.timed) append(" · ${ex.targetSec}s")
                                                    if (ex.unilateral) append(" · 1-ARM")
                                                    if (ex.bodyweight) append(" · BW")
                                                }
                                                Text(meta, style = MaterialTheme.typography.bodySmall, color = Color.Gray)
                                            }
                                            MuscleMapCanvas(
                                                profile = ExerciseMuscleDatabase.profile(ex.id, ex.group.raw),
                                                modifier = Modifier.size(40.dp)
                                            )
                                            IconButton(onClick = { addingExercise = ex }) {
                                                Icon(Icons.Default.Add, contentDescription = null, tint = Color(0xFF00DD66))
                                            }
                                        }
                                    }
                                }
                            }
                            item { Spacer(Modifier.height(24.dp)) }
                        }
                    }
                }
            }
        }
    }

    previewExercise?.let { ex ->
        ExercisePreviewDialog(
            exerciseId = ex.id,
            title = ex.localizedName(lang),
            groupLabel = ex.group.localizedName(lang),
            lang = lang,
            onAdd = {
                previewExercise = null
                addingExercise = ex
            },
            onDismiss = { previewExercise = null }
        )
    }

    addingExercise?.let { ex ->
        val buildPlanned = {
            PlannedExercise(
                exerciseId = ex.id,
                name = ex.localizedName(lang),
                group = ex.group.localizedName(lang),
                sets = 3,
                reps = if (ex.timed) 1 else 12,
                weightKg = ex.defaultWeightKg,
                restSec = 90,
                unilateral = ex.unilateral,
                bodyweight = ex.bodyweight,
                timed = ex.timed,
                targetSec = ex.targetSec
            ).normalized()
        }
        AlertDialog(
            onDismissRequest = { addingExercise = null },
            title = { Text(stringResource(R.string.gallery_add_to_workout)) },
            text = {
                LazyColumn(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(store.plans, key = { it.id }) { plan ->
                        OutlinedButton(
                            onClick = {
                                store.updatePlan(plan.copy(exercises = plan.exercises + buildPlanned()))
                                Toast.makeText(
                                    context,
                                    context.getString(R.string.gallery_added_toast, plan.title),
                                    Toast.LENGTH_SHORT
                                ).show()
                                addingExercise = null
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(plan.title)
                        }
                    }
                    item {
                        Button(
                            onClick = {
                                val title = ex.localizedName(lang)
                                store.addPlan(WorkoutPlan(title = title, exercises = listOf(buildPlanned())))
                                Toast.makeText(
                                    context,
                                    context.getString(R.string.gallery_added_toast, title),
                                    Toast.LENGTH_SHORT
                                ).show()
                                addingExercise = null
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(stringResource(R.string.gallery_create_with_exercise))
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { addingExercise = null }) { Text(stringResource(R.string.editor_cancel)) }
            }
        )
    }
}

@Composable
private fun ImportWorkoutDialog(
    store: WorkoutStore,
    initialUriString: String? = null,
    initialSharedText: String? = null,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val clipboard = LocalClipboardManager.current
    val scope = rememberCoroutineScope()

    var mode by remember { mutableIntStateOf(if (!initialSharedText.isNullOrBlank()) 1 else 0) }
    var urlInput by remember { mutableStateOf("") }
    var isLoadingUrl by remember { mutableStateOf(false) }
    var rawText by remember {
        mutableStateOf(
            initialSharedText ?: "Upper Strength\nBench Press 4x10 60kg\nLat Pulldown 4x12 50kg\nA1. Lateral Raise 3x15 8kg\nA2. Triceps Pushdown 3x15 25kg\nPlank 3x60s"
        )
    }
    var preview by remember { mutableStateOf<List<WorkoutPlan>>(emptyList()) }
    var errorMsg by remember { mutableStateOf<String?>(null) }

    fun parseRawString(input: String) {
        try {
            val trimmed = input.trim()
            preview = if (trimmed.startsWith("{") || trimmed.startsWith("[")) {
                WorkoutImporter.parseJsonBundle(trimmed)
            } else {
                listOf(WorkoutImporter.parseText(trimmed))
            }
            errorMsg = null
        } catch (e: Exception) {
            errorMsg = e.message
            preview = emptyList()
        }
    }

    fun loadFromUri(uri: Uri) {
        try {
            val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                ?: throw WorkoutImporter.ImportException("Could not read file")
            preview = WorkoutImporter.parseAutoBytes(bytes)
            errorMsg = null
        } catch (e: Exception) {
            errorMsg = e.message
            preview = emptyList()
        }
    }

    LaunchedEffect(initialUriString, initialSharedText) {
        if (!initialUriString.isNullOrBlank()) {
            loadFromUri(Uri.parse(initialUriString))
        } else if (!initialSharedText.isNullOrBlank()) {
            parseRawString(initialSharedText)
        }
    }

    val fileLauncher = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) loadFromUri(uri)
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.import_title)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                TabRow(selectedTabIndex = mode) {
                    Tab(
                        selected = mode == 0,
                        onClick = { mode = 0 },
                        text = { Text(stringResource(R.string.import_cloud_tab)) }
                    )
                    Tab(
                        selected = mode == 1,
                        onClick = { mode = 1 },
                        text = { Text(stringResource(R.string.import_text_tab)) }
                    )
                }

                if (mode == 0) {
                    Text(
                        text = stringResource(R.string.import_cloud_hint),
                        style = MaterialTheme.typography.bodySmall,
                        color = Color.Gray
                    )

                    Button(
                        onClick = {
                            fileLauncher.launch(
                                arrayOf("application/json", "text/plain", "application/octet-stream", "*/*")
                            )
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Icon(Icons.Default.CloudDownload, contentDescription = null)
                        Text("  ${stringResource(R.string.import_pick_cloud_file)}")
                    }

                    OutlinedTextField(
                        value = urlInput,
                        onValueChange = { urlInput = it },
                        placeholder = { Text(stringResource(R.string.import_url_placeholder)) },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )

                    OutlinedButton(
                        onClick = {
                            val resolved = WorkoutImporter.resolveCloudDownloadUrl(urlInput)
                            if (resolved.isBlank()) return@OutlinedButton
                            isLoadingUrl = true
                            errorMsg = null
                            scope.launch {
                                try {
                                    val bytes = withContext(Dispatchers.IO) {
                                        val conn = (URL(resolved).openConnection() as HttpURLConnection).apply {
                                            connectTimeout = 12000
                                            readTimeout = 12000
                                            instanceFollowRedirects = true
                                        }
                                        conn.inputStream.use { it.readBytes() }
                                    }
                                    preview = WorkoutImporter.parseAutoBytes(bytes)
                                } catch (e: Exception) {
                                    errorMsg = e.message ?: "Download failed"
                                    preview = emptyList()
                                } finally {
                                    isLoadingUrl = false
                                }
                            }
                        },
                        enabled = urlInput.isNotBlank() && !isLoadingUrl,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        if (isLoadingUrl) {
                            CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp)
                        } else {
                            Text(stringResource(R.string.import_load_url))
                        }
                    }
                } else {
                    OutlinedTextField(
                        value = rawText,
                        onValueChange = { rawText = it },
                        modifier = Modifier.fillMaxWidth().height(130.dp),
                        textStyle = MaterialTheme.typography.bodySmall
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OutlinedButton(
                            onClick = {
                                val clip = clipboard.getText()?.text
                                if (!clip.isNullOrBlank()) {
                                    rawText = clip
                                    parseRawString(clip)
                                }
                            },
                            modifier = Modifier.weight(1f)
                        ) {
                            Icon(Icons.Default.ContentPaste, contentDescription = null, modifier = Modifier.size(16.dp))
                            Text(" ${stringResource(R.string.import_paste_clipboard)}", maxLines = 1)
                        }
                        Button(
                            onClick = { parseRawString(rawText) },
                            modifier = Modifier.weight(1f)
                        ) { Text(stringResource(R.string.import_parse)) }
                    }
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
