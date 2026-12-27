package pl.sergiuszmalcew.strengthhud.ui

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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import pl.sergiuszmalcew.strengthhud.R
import pl.sergiuszmalcew.strengthhud.core.CatalogExercise
import pl.sergiuszmalcew.strengthhud.core.ExerciseMuscleDatabase
import pl.sergiuszmalcew.strengthhud.core.MuscleGroup
import pl.sergiuszmalcew.strengthhud.core.PlannedExercise
import pl.sergiuszmalcew.strengthhud.core.WeightUnitPref
import pl.sergiuszmalcew.strengthhud.core.WorkoutPlan
import pl.sergiuszmalcew.strengthhud.core.WorkoutStore

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WorkoutEditorScreen(
    initialPlan: WorkoutPlan,
    store: WorkoutStore,
    onDismiss: () -> Unit,
    onSave: (WorkoutPlan) -> Unit
) {
    var title by remember { mutableStateOf(initialPlan.title) }
    var warmupMin by remember { mutableIntStateOf(initialPlan.warmupSec / 60) }
    var transSec by remember { mutableIntStateOf(initialPlan.transitionRestSec) }
    var cooldownMin by remember { mutableIntStateOf(initialPlan.cooldownSec / 60) }
    var exercises by remember { mutableStateOf(initialPlan.exercises) }

    var showLibrary by remember { mutableStateOf(false) }
    var editingIndex by remember { mutableStateOf<Int?>(null) }
    var previewPlanned by remember { mutableStateOf<PlannedExercise?>(null) }

    val lang = store.appLanguage.resolvedCode()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.editor_title)) },
                navigationIcon = {
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = stringResource(R.string.editor_cancel))
                    }
                },
                actions = {
                    TextButton(
                        onClick = {
                            onSave(
                                initialPlan.copy(
                                    title = title.trim().ifEmpty { "Workout" },
                                    warmupSec = warmupMin * 60,
                                    transitionRestSec = transSec,
                                    cooldownSec = cooldownMin * 60,
                                    exercises = exercises
                                )
                            )
                        },
                        enabled = title.isNotBlank()
                    ) {
                        Text(stringResource(R.string.editor_save), fontWeight = FontWeight.Bold)
                    }
                }
            )
        }
    ) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            item {
                OutlinedTextField(
                    value = title,
                    onValueChange = { title = it },
                    label = { Text(stringResource(R.string.editor_plan_name)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            }

            item {
                Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        StepperRow(stringResource(R.string.editor_warmup), "$warmupMin", { if (warmupMin > 0) warmupMin-- }, { if (warmupMin < 30) warmupMin++ })
                        StepperRow(stringResource(R.string.editor_transition), "${transSec}s", { if (transSec >= 15) transSec -= 15 }, { if (transSec <= 285) transSec += 15 })
                        StepperRow(stringResource(R.string.editor_cooldown), "$cooldownMin", { if (cooldownMin > 0) cooldownMin-- }, { if (cooldownMin < 30) cooldownMin++ })
                    }
                }
            }

            itemsIndexed(exercises, key = { _, ex -> ex.uuid }) { idx, ex ->
                Card(
                    modifier = Modifier.fillMaxWidth().clickable { editingIndex = idx }
                ) {
                    Row(
                        modifier = Modifier.padding(10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        ExerciseThumbnail(
                            exerciseId = ex.exerciseId,
                            fallbackGroup = ex.group,
                            size = 50.dp,
                            modifier = Modifier.clickable { previewPlanned = ex }
                        )
                        Column(Modifier.weight(1f)) {
                            val badge = buildString {
                                if (ex.supersetId.isNotEmpty()) append("[SS ${ex.supersetId}] ")
                                if (ex.warmupSets > 0) append("+${ex.warmupSets} WU · ")
                            }
                            Text("$badge${ex.name}", fontWeight = FontWeight.Bold)
                            val goal = if (ex.timed) "${ex.sets}x${ex.targetSec}s" else "${ex.sets}x${ex.reps}"
                            val w = store.unitPref.formatWeight(ex.weightKg, ex.bodyweight, lang)
                            Text("$goal · $w · Rest ${ex.restSec}s", style = MaterialTheme.typography.bodySmall, color = Color.Gray)
                        }
                        IconButton(onClick = { exercises = exercises.filterIndexed { i, _ -> i != idx } }) {
                            Icon(Icons.Default.Delete, contentDescription = null, tint = Color(0xFFFF5555))
                        }
                    }
                }
            }

            item {
                Button(
                    onClick = { showLibrary = true },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Icon(Icons.Default.Add, contentDescription = null)
                    Text("  ${stringResource(R.string.editor_add_exercise)}")
                }
                Spacer(Modifier.height(32.dp))
            }
        }
    }

    if (showLibrary) {
        ExerciseLibraryDialog(
            store = store,
            onSelect = { cat ->
                exercises = exercises + PlannedExercise(
                    exerciseId = cat.id,
                    name = cat.localizedName(lang),
                    group = cat.group.localizedName(lang),
                    sets = 3,
                    reps = if (cat.timed) 1 else 12,
                    weightKg = cat.defaultWeightKg,
                    restSec = 90,
                    unilateral = cat.unilateral,
                    bodyweight = cat.bodyweight,
                    timed = cat.timed,
                    targetSec = cat.targetSec
                ).normalized()
                showLibrary = false
            },
            onDismiss = { showLibrary = false }
        )
    }

    editingIndex?.let { idx ->
        if (idx in exercises.indices) {
            ExerciseDetailDialog(
                initial = exercises[idx],
                unitPref = store.unitPref,
                lang = lang,
                onPreview = { previewPlanned = exercises[idx] },
                onSave = { updated ->
                    exercises = exercises.toMutableList().also { it[idx] = updated }
                    editingIndex = null
                },
                onDismiss = { editingIndex = null }
            )
        }
    }

    previewPlanned?.let { ex ->
        ExercisePreviewDialog(
            exerciseId = ex.exerciseId,
            title = ex.name,
            groupLabel = ex.group,
            lang = lang,
            onDismiss = { previewPlanned = null }
        )
    }
}

@Composable
private fun StepperRow(label: String, value: String, onMinus: () -> Unit, onPlus: () -> Unit) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Text(label, modifier = Modifier.weight(1f))
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedButton(onClick = onMinus) { Text("-") }
            Text(value, fontWeight = FontWeight.Bold, color = Color(0xFF00BBFF))
            OutlinedButton(onClick = onPlus) { Text("+") }
        }
    }
}

@Composable
private fun ExerciseDetailDialog(
    initial: PlannedExercise,
    unitPref: WeightUnitPref,
    lang: String,
    onPreview: () -> Unit,
    onSave: (PlannedExercise) -> Unit,
    onDismiss: () -> Unit
) {
    var ex by remember { mutableStateOf(initial) }
    val ssOptions = listOf("", "A", "B", "C")
    val stepDisp = if (unitPref.isImperial) 5.0 else 2.5

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(ex.name) },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().clickable { onPreview() },
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    ExerciseThumbnail(exerciseId = ex.exerciseId, fallbackGroup = ex.group, size = 64.dp)
                    MuscleMapCanvas(
                        profile = ExerciseMuscleDatabase.profile(ex.exerciseId, ex.group),
                        modifier = Modifier.size(64.dp)
                    )
                    Spacer(Modifier.weight(1f))
                    Icon(Icons.Outlined.Info, contentDescription = null, tint = Color(0xFF00BBFF))
                }
                OutlinedTextField(value = ex.name, onValueChange = { ex = ex.copy(name = it) }, singleLine = true)
                StepperRow(stringResource(R.string.editor_working_sets), "${ex.sets}", { ex = ex.copy(sets = (ex.sets - 1).coerceAtLeast(1)) }, { ex = ex.copy(sets = (ex.sets + 1).coerceAtMost(20)) })
                StepperRow(stringResource(R.string.editor_warmup_sets), "${ex.warmupSets}", { ex = ex.copy(warmupSets = (ex.warmupSets - 1).coerceAtLeast(0)) }, { ex = ex.copy(warmupSets = (ex.warmupSets + 1).coerceAtMost(5)) })

                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text(stringResource(R.string.editor_timed))
                    Switch(checked = ex.timed, onCheckedChange = { ex = ex.copy(timed = it, targetSec = if (it && ex.targetSec <= 0) 45 else ex.targetSec) })
                }

                if (ex.timed) {
                    StepperRow(stringResource(R.string.editor_target_sec), "${ex.targetSec}s", { ex = ex.copy(targetSec = (ex.targetSec - 5).coerceAtLeast(10)) }, { ex = ex.copy(targetSec = (ex.targetSec + 5).coerceAtMost(300)) })
                } else {
                    StepperRow(stringResource(R.string.editor_target_reps), "${ex.reps}", { ex = ex.copy(reps = (ex.reps - 1).coerceAtLeast(1)) }, { ex = ex.copy(reps = (ex.reps + 1).coerceAtMost(100)) })
                }

                StepperRow(stringResource(R.string.editor_rest_sec), "${ex.restSec}s", { ex = ex.copy(restSec = (ex.restSec - 15).coerceAtLeast(15)) }, { ex = ex.copy(restSec = (ex.restSec + 15).coerceAtMost(600)) })

                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text(stringResource(R.string.editor_bodyweight))
                    Switch(checked = ex.bodyweight, onCheckedChange = { ex = ex.copy(bodyweight = it) })
                }

                if (!ex.bodyweight) {
                    StepperRow(
                        stringResource(R.string.editor_weight),
                        unitPref.formatWeight(ex.weightKg, false),
                        { ex = ex.copy(weightKg = unitPref.displayToKg((unitPref.kgToDisplay(ex.weightKg) - stepDisp).coerceAtLeast(0.0))) },
                        { ex = ex.copy(weightKg = unitPref.displayToKg(unitPref.kgToDisplay(ex.weightKg) + stepDisp)) }
                    )
                }

                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text(stringResource(R.string.editor_unilateral))
                    Switch(checked = ex.unilateral, onCheckedChange = { ex = ex.copy(unilateral = it) })
                }

                Text(stringResource(R.string.editor_superset), style = MaterialTheme.typography.labelMedium)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    ssOptions.forEach { opt ->
                        FilterChip(
                            selected = ex.supersetId == opt,
                            onClick = { ex = ex.copy(supersetId = opt) },
                            label = { Text(if (opt.isEmpty()) "-" else "SS $opt") }
                        )
                    }
                }
            }
        },
        confirmButton = {
            Button(onClick = { onSave(ex.normalized()) }) { Text(stringResource(R.string.editor_done)) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.editor_cancel)) }
        }
    )
}

@Composable
private fun ExerciseLibraryDialog(
    store: WorkoutStore,
    onSelect: (CatalogExercise) -> Unit,
    onDismiss: () -> Unit
) {
    val lang = store.appLanguage.resolvedCode()
    var query by remember { mutableStateOf("") }
    var selectedGroup by remember { mutableStateOf<MuscleGroup?>(null) }
    var showCustom by remember { mutableStateOf(false) }
    var previewCatalog by remember { mutableStateOf<CatalogExercise?>(null) }

    val filtered = remember(query, selectedGroup, store.customExercises.size) {
        store.allCatalogExercises.filter { ex ->
            (selectedGroup == null || ex.group == selectedGroup) &&
                (query.isBlank() || ex.localizedName(lang).contains(query, true) || ex.name.contains(query, true))
        }
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(R.string.library_title))
                TextButton(onClick = { showCustom = true }) { Text("+ Custom") }
            }
        },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    placeholder = { Text(stringResource(R.string.library_search)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    FilterChip(selected = selectedGroup == null, onClick = { selectedGroup = null }, label = { Text(stringResource(R.string.library_all)) })
                    MuscleGroup.entries.forEach { g ->
                        FilterChip(selected = selectedGroup == g, onClick = { selectedGroup = g }, label = { Text(g.localizedName(lang)) })
                    }
                }
                LazyColumn(modifier = Modifier.height(320.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(filtered, key = { it.id }) { ex ->
                        Card(modifier = Modifier.fillMaxWidth().clickable { onSelect(ex) }) {
                            Row(
                                modifier = Modifier.padding(8.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                ExerciseThumbnail(exerciseId = ex.id, fallbackGroup = ex.group.raw, size = 48.dp)
                                Column(Modifier.weight(1f)) {
                                    Text(ex.localizedName(lang), fontWeight = FontWeight.Medium)
                                    Text(ex.group.localizedName(lang), style = MaterialTheme.typography.bodySmall, color = Color.Gray)
                                }
                                MuscleMapCanvas(
                                    profile = ExerciseMuscleDatabase.profile(ex.id, ex.group.raw),
                                    modifier = Modifier.size(40.dp)
                                )
                                IconButton(onClick = { previewCatalog = ex }, modifier = Modifier.size(32.dp)) {
                                    Icon(Icons.Outlined.Info, contentDescription = null, tint = Color(0xFF00BBFF))
                                }
                            }
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.editor_cancel)) }
        }
    )

    previewCatalog?.let { ex ->
        ExercisePreviewDialog(
            exerciseId = ex.id,
            title = ex.localizedName(lang),
            groupLabel = ex.group.localizedName(lang),
            lang = lang,
            onAdd = {
                previewCatalog = null
                onSelect(ex)
            },
            onDismiss = { previewCatalog = null }
        )
    }

    if (showCustom) {
        var customName by remember { mutableStateOf("") }
        var customWeight by remember { mutableDoubleStateOf(20.0) }
        var customBw by remember { mutableStateOf(false) }

        AlertDialog(
            onDismissRequest = { showCustom = false },
            title = { Text(stringResource(R.string.library_custom_new)) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = customName, onValueChange = { customName = it }, singleLine = true)
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                        Text(stringResource(R.string.editor_bodyweight))
                        Switch(checked = customBw, onCheckedChange = { customBw = it })
                    }
                }
            },
            confirmButton = {
                Button(
                    enabled = customName.isNotBlank(),
                    onClick = {
                        val created = CatalogExercise(
                            id = "cust_${System.currentTimeMillis() / 1000}",
                            name = customName.trim(),
                            group = selectedGroup ?: MuscleGroup.FULL_BODY,
                            defaultWeightKg = if (customBw) 0.0 else customWeight,
                            bodyweight = customBw,
                            isCustom = true
                        )
                        store.addCustomExercise(created)
                        showCustom = false
                        onSelect(created)
                    }
                ) { Text(stringResource(R.string.editor_save)) }
            },
            dismissButton = {
                TextButton(onClick = { showCustom = false }) { Text(stringResource(R.string.editor_cancel)) }
            }
        )
    }
}
