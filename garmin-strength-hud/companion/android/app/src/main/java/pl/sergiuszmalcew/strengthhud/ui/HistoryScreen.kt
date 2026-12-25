package pl.sergiuszmalcew.strengthhud.ui

import android.content.Intent
import androidx.compose.foundation.Canvas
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
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.Card
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import pl.sergiuszmalcew.strengthhud.R
import pl.sergiuszmalcew.strengthhud.core.ExerciseProgressPoint
import pl.sergiuszmalcew.strengthhud.core.WorkoutStore
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HistoryScreen(
    store: WorkoutStore,
    storeVersion: Int
) {
    val context = LocalContext.current
    val logs = remember(storeVersion) { store.logs.toList() }
    var segment by remember { mutableIntStateOf(0) }
    var selectedExId by remember { mutableStateOf("") }
    val dateFmt = remember { SimpleDateFormat("dd MMM HH:mm", Locale.getDefault()) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.history_title)) },
                actions = {
                    if (logs.isNotEmpty()) {
                        IconButton(onClick = {
                            val csv = store.exportHistoryCsv()
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/csv"
                                putExtra(Intent.EXTRA_SUBJECT, "Strength HUD History CSV")
                                putExtra(Intent.EXTRA_TEXT, csv)
                            }
                            context.startActivity(Intent.createChooser(intent, "Export CSV"))
                        }) {
                            Icon(Icons.Default.Share, contentDescription = stringResource(R.string.history_export_csv))
                        }
                    }
                }
            )
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                FilterChip(selected = segment == 0, onClick = { segment = 0 }, label = { Text(stringResource(R.string.history_sessions)) })
                FilterChip(selected = segment == 1, onClick = { segment = 1 }, label = { Text(stringResource(R.string.history_progress)) })
            }

            if (logs.isEmpty()) {
                Text(stringResource(R.string.history_empty), color = Color.Gray, modifier = Modifier.padding(top = 24.dp))
            } else if (segment == 0) {
                LazyColumn(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    items(logs, key = { it.id }) { log ->
                        Card(Modifier.fillMaxWidth()) {
                            Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                    Text(log.title, fontWeight = FontWeight.Bold)
                                    Text("${(log.durationSec / 60).coerceAtLeast(1)}m", color = Color(0xFF00BBFF))
                                }
                                Text(dateFmt.format(Date(log.startedAtEpochSec * 1000L)), style = MaterialTheme.typography.bodySmall, color = Color.Gray)
                                Text(
                                    "${log.totalSets} sets · ${store.unitPref.formatVolume(log.totalVolumeKg)}",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = Color(0xFF00DD66)
                                )
                            }
                        }
                    }
                }
            } else {
                val exercises = remember(storeVersion) { store.loggedExercises() }
                val activeId = selectedExId.ifEmpty { exercises.firstOrNull()?.first ?: "" }
                val pr = remember(activeId, storeVersion) { store.personalRecord(activeId) }
                val points = remember(activeId, storeVersion) { store.progressSeries(activeId) }

                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    exercises.take(5).forEach { (id, name) ->
                        FilterChip(selected = id == activeId, onClick = { selectedExId = id }, label = { Text(name) })
                    }
                }

                if (pr != null) {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Card(Modifier.weight(1f)) {
                            Column(Modifier.padding(12.dp)) {
                                Text(stringResource(R.string.history_pr_weight), style = MaterialTheme.typography.labelSmall, color = Color.Gray)
                                Text(store.unitPref.formatWeight(pr.maxWeightKg, false), style = MaterialTheme.typography.titleLarge, color = Color(0xFF00BBFF), fontWeight = FontWeight.Bold)
                            }
                        }
                        Card(Modifier.weight(1f)) {
                            Column(Modifier.padding(12.dp)) {
                                Text(stringResource(R.string.history_pr_1rm), style = MaterialTheme.typography.labelSmall, color = Color.Gray)
                                Text(store.unitPref.formatWeight(pr.best1RMKg, false), style = MaterialTheme.typography.titleLarge, color = Color(0xFF00DD66), fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                }

                if (points.isNotEmpty()) {
                    Card(Modifier.fillMaxWidth()) {
                        Column(Modifier.padding(14.dp)) {
                            Text("Est. 1RM (${store.unitPref.unitLabel})", style = MaterialTheme.typography.labelMedium, color = Color.Gray)
                            Spacer(Modifier.height(8.dp))
                            ProgressLineChart(points = points, modifier = Modifier.fillMaxWidth().height(180.dp))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ProgressLineChart(points: List<ExerciseProgressPoint>, modifier: Modifier = Modifier) {
    Canvas(modifier = modifier) {
        if (points.isEmpty()) return@Canvas
        val values = points.map { it.best1RMKg.toFloat() }
        val minV = (values.minOrNull() ?: 0f) * 0.9f
        val maxV = ((values.maxOrNull() ?: 1f) * 1.1f).coerceAtLeast(minV + 1f)
        val range = maxV - minV

        val path = Path()
        values.forEachIndexed { idx, v ->
            val x = if (values.size == 1) size.width / 2f else (idx.toFloat() / (values.size - 1)) * size.width
            val y = size.height - ((v - minV) / range) * size.height
            if (idx == 0) path.moveTo(x, y) else path.lineTo(x, y)
            drawCircle(color = Color(0xFF00DD66), radius = 6f, center = Offset(x, y))
        }
        if (values.size > 1) {
            drawPath(path = path, color = Color(0xFF00DD66), style = Stroke(width = 4f))
        }
    }
}
