package pl.sergiuszmalcew.strengthhud.ui

import android.content.Context
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.drawable.AnimatedImageDrawable
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import android.widget.ImageView
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import pl.sergiuszmalcew.strengthhud.core.AnatomicalMuscle
import pl.sergiuszmalcew.strengthhud.core.ExerciseMuscleDatabase
import pl.sergiuszmalcew.strengthhud.core.ExerciseMuscleProfile

private fun loadExerciseWebpDrawable(context: Context, exerciseId: String): Drawable? {
    if (exerciseId.isBlank() || exerciseId.startsWith("cust_")) return null
    val assetPath = "exercises/$exerciseId.webp"
    return try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val source = ImageDecoder.createSource(context.assets, assetPath)
            val drawable = ImageDecoder.decodeDrawable(source)
            if (drawable is AnimatedImageDrawable) {
                drawable.repeatCount = AnimatedImageDrawable.REPEAT_INFINITE
                drawable.start()
            }
            drawable
        } else {
            context.assets.open(assetPath).use { stream ->
                val bmp = BitmapFactory.decodeStream(stream) ?: return null
                BitmapDrawable(context.resources, bmp)
            }
        }
    } catch (_: Exception) {
        null
    }
}

@Composable
fun ExerciseThumbnail(
    exerciseId: String,
    fallbackGroup: String,
    size: Dp = 54.dp,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val drawable = remember(exerciseId) { loadExerciseWebpDrawable(context, exerciseId) }
    val shape = RoundedCornerShape(10.dp)

    Box(
        modifier = modifier
            .size(size)
            .clip(shape)
            .background(Color(0xFF14181F))
            .border(1.dp, Color(0xFF2A3342), shape),
        contentAlignment = Alignment.Center
    ) {
        if (drawable != null) {
            AndroidView(
                factory = { ctx ->
                    ImageView(ctx).apply {
                        scaleType = ImageView.ScaleType.FIT_CENTER
                        setImageDrawable(drawable)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && drawable is AnimatedImageDrawable) {
                            drawable.start()
                        }
                    }
                },
                update = { iv ->
                    iv.setImageDrawable(drawable)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && drawable is AnimatedImageDrawable) {
                        drawable.start()
                    }
                },
                modifier = Modifier.fillMaxSize()
            )
        } else {
            MuscleMapCanvas(
                profile = ExerciseMuscleDatabase.profile(exerciseId, fallbackGroup),
                modifier = Modifier.fillMaxSize().padding(3.dp)
            )
        }
    }
}

private object AndroidMusclePaths {
    const val SILHOUETTE =
        "M 0,14 C 10,14 14,22 14,32 C 14,41 9.5,47 7,49 L 8,56 C 14,58 22,60 28,63 " +
        "C 35,66 39,72 41,82 L 45,112 L 50,146 L 54,162 C 55,168 51,173 47,172 C 44,171 42,166 41,160 " +
        "L 35,134 L 30,104 L 26,95 C 25,112 22,128 21,142 C 22,152 24,160 25,172 " +
        "C 26,192 24,212 20,228 C 22,244 21,264 17,280 L 19,292 C 20,296 16,299 11,299 C 7,299 5,295 6,290 " +
        "L 8,278 C 6,260 5,244 6,228 C 4,210 2,190 2,174 L 0,170 " +
        "L -2,174 C -2,190 -4,210 -6,228 C -5,244 -6,260 -8,278 L -6,290 C -5,295 -7,299 -11,299 C -16,299 -20,296 -19,292 " +
        "L -17,280 C -21,264 -22,244 -20,228 C -24,212 -26,192 -25,172 C -24,160 -22,152 -21,142 C -22,128 -25,112 -26,95 " +
        "L -30,104 L -35,134 L -41,160 C -42,166 -44,171 -47,172 C -51,173 -55,168 -54,162 " +
        "L -50,146 L -45,112 L -41,82 C -39,72 -35,66 -28,63 C -22,60 -14,58 -8,56 " +
        "L -7,49 C -9.5,47 -14,41 -14,32 C -14,22 -10,14 0,14 Z"

    val frontHalf: List<Pair<AnatomicalMuscle, List<String>>> = listOf(
        AnatomicalMuscle.TRAPS_UPPER to listOf("M 6,52 C 11,55 18,59 24,62 C 19,65 13,65 7,62 Z"),
        AnatomicalMuscle.CHEST to listOf("M 1.5,67 C 9,66 19,67 24,71 C 25,79 23,88 18,93 C 12,95 5,94 1.5,90 Z"),
        AnatomicalMuscle.DELTS_FRONT to listOf("M 24,65 C 30,66 34,71 35,79 C 33,85 28,87 25,84 C 24,77 24,70 24,65 Z"),
        AnatomicalMuscle.DELTS_SIDE to listOf("M 31,66 C 37,69 40,76 40,86 C 37,89 34,87 34,81 C 34,74 33,69 31,66 Z"),
        AnatomicalMuscle.BICEPS to listOf("M 28,88 C 33,87 37,91 38,101 C 38,110 35,118 32,120 C 29,117 28,108 28,98 Z"),
        AnatomicalMuscle.FOREARMS to listOf("M 34,121 C 39,120 43,127 45,140 C 46,149 45,155 42,156 C 39,154 37,145 35,134 Z"),
        AnatomicalMuscle.ABS to listOf(
            "M 1.5,96 L 10.5,97 C 11,102 10.5,107 9.5,109 L 1.5,109 Z",
            "M 1.5,111.5 L 10,111.5 C 10.5,117 10,122 9,124.5 L 1.5,124.5 Z",
            "M 1.5,127 L 9.2,127 C 9.5,133 9,138 8,140.5 L 1.5,140.5 Z",
            "M 1.5,143 L 8,143 C 7.5,151 5.5,158 1.5,161 Z"
        ),
        AnatomicalMuscle.OBLIQUES to listOf("M 12,97 C 17,96 22,95 23,103 C 22,115 20,129 20,141 C 18,148 14,151 11,147 C 11,134 12,115 12,97 Z"),
        AnatomicalMuscle.ABDUCTORS to listOf("M 21,152 C 24,158 25,169 24,180 C 21,179 19,172 19,163 Z"),
        AnatomicalMuscle.ADDUCTORS to listOf("M 3,174 C 6,174 10,179 10,192 C 9,205 7,214 5,216 C 3.5,204 3,188 3,174 Z"),
        AnatomicalMuscle.QUADS to listOf(
            "M 11,168 C 17,169 23,176 23,194 C 22,208 19,218 16,221 C 13,217 11,203 11,185 Z",
            "M 8,175 C 12,175 15,186 15,204 C 14,216 11,222 8,220 C 7,210 7,192 8,175 Z"
        ),
        AnatomicalMuscle.CALVES to listOf(
            "M 16,236 C 20,242 20,256 17,269 C 15,264 15,250 16,236 Z",
            "M 8,238 C 11,241 11,254 9,264 C 7,258 7,246 8,238 Z"
        )
    )

    val backHalf: List<Pair<AnatomicalMuscle, List<String>>> = listOf(
        AnatomicalMuscle.TRAPS_UPPER to listOf("M 1,49 C 8,51 17,57 25,62 C 21,67 13,70 1,68 Z"),
        AnatomicalMuscle.TRAPS_MID to listOf("M 1.5,70 C 10,70 18,72 20,78 C 18,88 12,98 1.5,104 Z"),
        AnatomicalMuscle.DELTS_REAR to listOf("M 23,66 C 30,66 36,71 37,81 C 34,86 28,87 24,82 C 23,76 23,70 23,66 Z"),
        AnatomicalMuscle.DELTS_SIDE to listOf("M 33,68 C 38,71 41,78 40,86 C 37,87 35,84 35,78 Z"),
        AnatomicalMuscle.LATS to listOf("M 19,82 C 24,84 26,92 25,104 C 23,116 20,127 16,133 C 11,126 10,115 11,105 C 14,98 17,90 19,82 Z"),
        AnatomicalMuscle.LOWER_BACK to listOf("M 1.5,108 C 7,108 11,115 12,128 C 12,139 9,147 1.5,148 Z"),
        AnatomicalMuscle.TRICEPS to listOf("M 28,87 C 34,86 39,92 40,104 C 40,113 37,120 33,121 C 30,115 28,104 28,87 Z"),
        AnatomicalMuscle.FOREARMS to listOf("M 35,122 C 40,121 44,129 46,142 C 47,151 45,156 42,157 C 39,153 37,143 35,132 Z"),
        AnatomicalMuscle.GLUTES to listOf("M 1.5,150 C 11,149 20,154 22,164 C 23,174 19,183 11,184 C 5,184 1.5,179 1.5,171 Z"),
        AnatomicalMuscle.ABDUCTORS to listOf("M 19,153 C 23,157 25,166 24,175 C 21,173 20,164 19,153 Z"),
        AnatomicalMuscle.HAMSTRINGS to listOf("M 5,186 C 12,186 20,185 21,196 C 20,211 17,223 13,227 C 8,225 5,213 5,198 Z"),
        AnatomicalMuscle.CALVES to listOf("M 8,234 C 14,233 20,240 19,254 C 18,263 14,268 11,267 C 8,262 7,248 8,234 Z")
    )

    fun parsePath(d: String, originX: Float, originY: Float, scale: Float, mirrorX: Boolean = false): Path {
        val path = Path()
        val tokens = d.replace(",", " ").trim().split(Regex("\\s+"))
        var i = 0
        var cmd = ""
        fun nextF(): Float = tokens[i++].toFloatOrNull() ?: 0f
        fun tx(x: Float): Float = originX + (if (mirrorX) -x else x) * scale
        fun ty(y: Float): Float = originY + y * scale

        while (i < tokens.size) {
            val t = tokens[i]
            if (t == "M" || t == "L" || t == "C" || t == "Q" || t == "Z") {
                cmd = t
                i++
                if (cmd == "Z") path.close()
                continue
            }
            when (cmd) {
                "M" -> {
                    path.moveTo(tx(nextF()), ty(nextF()))
                    cmd = "L"
                }
                "L" -> path.lineTo(tx(nextF()), ty(nextF()))
                "Q" -> {
                    val cx = tx(nextF()); val cy = ty(nextF())
                    val x = tx(nextF()); val y = ty(nextF())
                    path.quadraticTo(cx, cy, x, y)
                }
                "C" -> {
                    val c1x = tx(nextF()); val c1y = ty(nextF())
                    val c2x = tx(nextF()); val c2y = ty(nextF())
                    val x = tx(nextF()); val y = ty(nextF())
                    path.cubicTo(c1x, c1y, c2x, c2y, x, y)
                }
                else -> i++
            }
        }
        return path
    }
}

@Composable
fun MuscleMapCanvas(
    profile: ExerciseMuscleProfile,
    modifier: Modifier = Modifier
) {
    val primarySet = remember(profile) { profile.primary.toSet() }
    val secondarySet = remember(profile) { profile.secondary.toSet() }

    Canvas(modifier = modifier.aspectRatio(320f / 308f)) {
        val scale = minOf(size.width / 320f, size.height / 308f)
        val offX = (size.width - 320f * scale) / 2f
        val offY = (size.height - 308f * scale) / 2f

        val baseFill = Color(0xFF232C3B)
        val baseStroke = Color(0xFF3C4A60)
        val inactiveFill = Color(0xFF232B38)
        val inactiveStroke = Color(0xFF303B4D)
        val primaryFill = Color(0xFFFF4455)
        val secondaryFill = Color(0xFFFFAA00)

        fun drawFigure(centerX: Float, muscles: List<Pair<AnatomicalMuscle, List<String>>>) {
            val ox = offX + centerX * scale
            val oy = offY + 4f * scale
            val bodyPath = AndroidMusclePaths.parsePath(AndroidMusclePaths.SILHOUETTE, ox, oy, scale, false)
            drawPath(bodyPath, color = baseFill)
            drawPath(bodyPath, color = baseStroke, style = Stroke(width = maxOf(1f, 1.3f * scale)))

            for (mirror in listOf(false, true)) {
                for ((muscle, paths) in muscles) {
                    val isPrimary = primarySet.contains(muscle)
                    val isSecondary = secondarySet.contains(muscle)
                    val fill = when {
                        isPrimary -> primaryFill
                        isSecondary -> secondaryFill
                        else -> inactiveFill
                    }
                    val stroke = when {
                        isPrimary -> Color(0xFFFF6B78)
                        isSecondary -> Color(0xFFFFC247)
                        else -> inactiveStroke
                    }
                    for (d in paths) {
                        val p = AndroidMusclePaths.parsePath(d, ox, oy, scale, mirror)
                        drawPath(p, color = fill)
                        drawPath(p, color = stroke, style = Stroke(width = maxOf(0.6f, (if (isPrimary) 1.0f else 0.7f) * scale)))
                    }
                }
            }
        }

        drawFigure(82f, AndroidMusclePaths.frontHalf)
        drawFigure(238f, AndroidMusclePaths.backHalf)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ExercisePreviewDialog(
    exerciseId: String,
    title: String,
    groupLabel: String,
    lang: String,
    onAdd: (() -> Unit)? = null,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val drawable = remember(exerciseId) { loadExerciseWebpDrawable(context, exerciseId) }
    val profile = remember(exerciseId, groupLabel) { ExerciseMuscleDatabase.profile(exerciseId, groupLabel) }
    val shape = RoundedCornerShape(12.dp)

    AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Column {
                Text(title, fontWeight = FontWeight.Bold)
                Text(groupLabel, style = MaterialTheme.typography.bodySmall, color = Color(0xFF00BBFF))
            }
        },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                if (drawable != null) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .aspectRatio(1f)
                            .clip(shape)
                            .background(Color(0xFF14181F))
                            .border(1.dp, Color(0xFF2A3342), shape)
                    ) {
                        AndroidView(
                            factory = { ctx ->
                                ImageView(ctx).apply {
                                    scaleType = ImageView.ScaleType.FIT_CENTER
                                    setImageDrawable(drawable)
                                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && drawable is AnimatedImageDrawable) {
                                        drawable.start()
                                    }
                                }
                            },
                            modifier = Modifier.fillMaxSize()
                        )
                    }
                }

                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(210.dp)
                        .clip(shape)
                        .background(Color(0xFF14181F))
                        .border(1.dp, Color(0xFF2A3342), shape)
                        .padding(10.dp),
                    contentAlignment = Alignment.Center
                ) {
                    MuscleMapCanvas(profile = profile, modifier = Modifier.fillMaxSize())
                }

                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    profile.primary.forEach { m ->
                        Text(
                            text = m.localizedName(lang),
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color(0xFFFF7A87),
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(Color(0x33FF4455))
                                .padding(horizontal = 10.dp, vertical = 4.dp)
                        )
                    }
                    profile.secondary.forEach { m ->
                        Text(
                            text = m.localizedName(lang),
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color(0xFFFFC54D),
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(Color(0x28FFAA00))
                                .padding(horizontal = 10.dp, vertical = 4.dp)
                        )
                    }
                }
            }
        },
        confirmButton = {
            if (onAdd != null) {
                Button(onClick = { onAdd(); onDismiss() }) {
                    Text(if (lang == "ru") "+ Добавить" else if (lang == "pl") "+ Dodaj" else "+ Add")
                }
            } else {
                TextButton(onClick = onDismiss) { Text("OK") }
            }
        },
        dismissButton = {
            if (onAdd != null) {
                TextButton(onClick = onDismiss) {
                    Text(if (lang == "ru") "Закрыть" else if (lang == "pl") "Zamknij" else "Close")
                }
            }
        }
    )
}
