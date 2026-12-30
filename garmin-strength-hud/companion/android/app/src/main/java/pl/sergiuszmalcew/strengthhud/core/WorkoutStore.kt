package pl.sergiuszmalcew.strengthhud.core

import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlin.math.round

/**
 * Atomic JSON-backed store for workouts, custom exercises, history logs, Smart Progression,
 * 1RM / PR analytics, and CSV export (parity with iOS WorkoutStore.swift).
 */
class WorkoutStore(private val storageFile: File) {

    var plans: MutableList<WorkoutPlan> = mutableListOf()
        private set
    var customExercises: MutableList<CatalogExercise> = mutableListOf()
        private set
    var logs: MutableList<WorkoutLog> = mutableListOf()
        private set
    var unitPref: WeightUnitPref = WeightUnitPref.AUTO
    var appLanguage: AppLanguage = AppLanguage.AUTO
    var voiceFilter: VoiceEventFilter = VoiceEventFilter()
    var smartProgressionEnabled: Boolean = true

    var onChanged: (() -> Unit)? = null

    val allCatalogExercises: List<CatalogExercise>
        get() = customExercises + BuiltInCatalog.exercises

    init {
        load()
    }

    private fun load() {
        if (storageFile.exists()) {
            try {
                val root = JSONObject(storageFile.readText(Charsets.UTF_8))
                unitPref = WeightUnitPref.fromRaw(root.optString("unitPref", "auto"))
                appLanguage = AppLanguage.fromRaw(root.optString("appLanguage", "auto"))
                smartProgressionEnabled = root.optBoolean("smartProgressionEnabled", true)
                root.optJSONObject("voiceFilter")?.let { vf ->
                    voiceFilter = VoiceEventFilter(
                        workoutStart = vf.optBoolean("workoutStart", true),
                        transition = vf.optBoolean("transition", true),
                        setStart = vf.optBoolean("setStart", true),
                        switchArm = vf.optBoolean("switchArm", true),
                        supersetNext = vf.optBoolean("supersetNext", true),
                        restStart = vf.optBoolean("restStart", true),
                        warn10s = vf.optBoolean("warn10s", true),
                        timerDone = vf.optBoolean("timerDone", true),
                        restMinute = vf.optBoolean("restMinute", true),
                        pauseResume = vf.optBoolean("pauseResume", true),
                        workoutDone = vf.optBoolean("workoutDone", true)
                    )
                }

                plans = mutableListOf()
                root.optJSONArray("plans")?.let { arr ->
                    for (i in 0 until arr.length()) {
                        arr.optJSONObject(i)?.let { plans.add(decodePlan(it)) }
                    }
                }

                customExercises = mutableListOf()
                root.optJSONArray("customExercises")?.let { arr ->
                    for (i in 0 until arr.length()) {
                        arr.optJSONObject(i)?.let { customExercises.add(decodeCatalogEx(it)) }
                    }
                }

                logs = mutableListOf()
                root.optJSONArray("logs")?.let { arr ->
                    for (i in 0 until arr.length()) {
                        arr.optJSONObject(i)?.let { logs.add(decodeLog(it)) }
                    }
                }
                logs.sortByDescending { it.startedAtEpochSec }
                return
            } catch (_: Exception) {
                // Fall back to fresh starter plans
            }
        }

        plans = BuiltInCatalog.starterPlans(AppLanguage.AUTO.resolvedCode()).toMutableList()
        save()
    }

    fun save() {
        val root = JSONObject()
        root.put("unitPref", unitPref.raw)
        root.put("appLanguage", appLanguage.raw)
        root.put("smartProgressionEnabled", smartProgressionEnabled)

        val vf = JSONObject().apply {
            put("workoutStart", voiceFilter.workoutStart)
            put("transition", voiceFilter.transition)
            put("setStart", voiceFilter.setStart)
            put("switchArm", voiceFilter.switchArm)
            put("supersetNext", voiceFilter.supersetNext)
            put("restStart", voiceFilter.restStart)
            put("warn10s", voiceFilter.warn10s)
            put("timerDone", voiceFilter.timerDone)
            put("restMinute", voiceFilter.restMinute)
            put("pauseResume", voiceFilter.pauseResume)
            put("workoutDone", voiceFilter.workoutDone)
        }
        root.put("voiceFilter", vf)

        root.put("plans", JSONArray().apply { plans.forEach { put(encodePlan(it)) } })
        root.put("customExercises", JSONArray().apply { customExercises.forEach { put(encodeCatalogEx(it)) } })
        root.put("logs", JSONArray().apply { logs.forEach { put(encodeLog(it)) } })

        storageFile.parentFile?.mkdirs()
        val tmp = File(storageFile.parentFile, "${storageFile.name}.tmp")
        tmp.writeText(root.toString(), Charsets.UTF_8)
        tmp.renameTo(storageFile)
        onChanged?.invoke()
    }

    // MARK: - Plan CRUD

    fun addPlan(plan: WorkoutPlan) {
        plans.add(plan)
        save()
    }

    fun updatePlan(plan: WorkoutPlan) {
        val idx = plans.indexOfFirst { it.id == plan.id }
        if (idx >= 0) plans[idx] = plan else plans.add(plan)
        save()
    }

    fun duplicatePlan(plan: WorkoutPlan) {
        val copy = plan.copy(
            id = "w_${System.currentTimeMillis() / 1000}_${(100..999).random()}",
            title = "${plan.title} Copy",
            exercises = plan.exercises.map { it.copy(uuid = java.util.UUID.randomUUID().toString()) }
        )
        plans.add(copy)
        save()
    }

    fun deletePlan(planId: String) {
        plans.removeAll { it.id == planId }
        save()
    }

    fun addCustomExercise(ex: CatalogExercise) {
        customExercises.add(0, ex.copy(isCustom = true))
        save()
    }

    // MARK: - Log Ingestion & Smart Progression

    fun ingestWorkoutLog(log: WorkoutLog): List<String> {
        if (logs.any { it.id == log.id }) return emptyList()
        logs.add(0, log)
        logs.sortByDescending { it.startedAtEpochSec }

        val progressed = if (smartProgressionEnabled) applySmartProgression(log) else emptyList()
        save()
        return progressed
    }

    private fun recommendedStepKg(group: String, currentWeightKg: Double): Double {
        val g = group.lowercase()
        val isSmall = currentWeightKg < 16.0 ||
            g.contains("arm") || g.contains("рук") || g.contains("ramion") ||
            g.contains("shoulder") || g.contains("плеч") || g.contains("bark")
        if (isSmall) {
            return if (unitPref.isImperial) (2.0 / WeightUnitPref.KG_TO_LB) else 1.0
        }
        val isLegs = (g.contains("leg") || g.contains("ног") || g.contains("nog")) && currentWeightKg >= 40.0
        if (isLegs) {
            return if (unitPref.isImperial) (10.0 / WeightUnitPref.KG_TO_LB) else 5.0
        }
        return if (unitPref.isImperial) (5.0 / WeightUnitPref.KG_TO_LB) else 2.5
    }

    private fun applySmartProgression(log: WorkoutLog): List<String> {
        val planIdx = plans.indexOfFirst { it.id == log.planId }
        if (planIdx < 0) return emptyList()

        val plan = plans[planIdx]
        val progressed = mutableListOf<String>()

        val updatedExercises = plan.exercises.map { planned ->
            if (planned.bodyweight || planned.timed || planned.weightKg <= 0.0) {
                planned
            } else {
                val working = log.sets.filter { it.exerciseId == planned.exerciseId && !it.isWarmup }
                val allHit = working.size >= planned.sets && working.all {
                    it.reps >= planned.reps && it.weightKg >= (planned.weightKg - 0.1)
                }
                if (allHit) {
                    val stepKg = recommendedStepKg(planned.group, planned.weightKg)
                    progressed.add(planned.name)
                    planned.copy(weightKg = round((planned.weightKg + stepKg) * 10.0) / 10.0)
                } else {
                    planned
                }
            }
        }

        if (progressed.isNotEmpty()) {
            plans[planIdx] = plan.copy(exercises = updatedExercises)
        }
        return progressed
    }

    fun deleteLog(logId: String) {
        logs.removeAll { it.id == logId }
        save()
    }

    // MARK: - Analytics (1RM, Progress Series, PRs, CSV Export)

    fun loggedExercises(): List<Pair<String, String>> {
        val seen = linkedMapOf<String, String>()
        for (log in logs) {
            for (s in log.sets) {
                if (s.exerciseId.isNotEmpty() && !seen.containsKey(s.exerciseId)) {
                    seen[s.exerciseId] = s.exerciseName
                }
            }
        }
        return seen.entries.map { it.key to it.value }.sortedBy { it.second }
    }

    fun progressSeries(exerciseId: String): List<ExerciseProgressPoint> {
        val points = mutableListOf<ExerciseProgressPoint>()
        for (log in logs.asReversed()) {
            val matching = log.sets.filter { it.exerciseId == exerciseId && !it.isWarmup }
            if (matching.isEmpty()) continue
            points.add(
                ExerciseProgressPoint(
                    id = "${log.id}_$exerciseId",
                    dateEpochSec = log.startedAtEpochSec,
                    maxWeightKg = matching.maxOf { it.weightKg },
                    totalVolumeKg = matching.sumOf { it.volumeKg },
                    best1RMKg = matching.maxOf { it.estimated1RMKg }
                )
            )
        }
        return points
    }

    fun personalRecord(exerciseId: String): ExercisePR? {
        var bestWeight = 0.0
        var best1RM = 0.0
        var bestDate = 0L
        var name = exerciseId

        for (log in logs) {
            for (s in log.sets) {
                if (s.exerciseId == exerciseId && !s.isWarmup) {
                    name = s.exerciseName
                    if (s.weightKg > bestWeight) bestWeight = s.weightKg
                    if (s.estimated1RMKg > best1RM) {
                        best1RM = s.estimated1RMKg
                        bestDate = log.startedAtEpochSec
                    }
                }
            }
        }
        if (bestWeight <= 0.0 && best1RM <= 0.0) return null
        return ExercisePR(exerciseId, name, bestWeight, best1RM, bestDate)
    }

    fun exportHistoryCsv(): String {
        val iso = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }
        val rows = mutableListOf("date,workout,exercise_id,exercise_name,set,is_warmup,reps,weight_kg,duration_sec,rest_sec,volume_kg,est_1rm_kg")
        for (log in logs) {
            val dateStr = iso.format(Date(log.startedAtEpochSec * 1000L))
            val title = escapeCsv(log.title)
            for (s in log.sets) {
                rows.add(
                    listOf(
                        dateStr,
                        title,
                        escapeCsv(s.exerciseId),
                        escapeCsv(s.exerciseName),
                        s.setNumber.toString(),
                        if (s.isWarmup) "1" else "0",
                        s.reps.toString(),
                        String.format(Locale.US, "%.1f", s.weightKg),
                        s.durationSec.toString(),
                        s.restBeforeSec.toString(),
                        String.format(Locale.US, "%.1f", s.volumeKg),
                        String.format(Locale.US, "%.1f", s.estimated1RMKg)
                    ).joinToString(",")
                )
            }
        }
        return rows.joinToString("\n")
    }

    private fun escapeCsv(s: String): String =
        if (s.contains(',') || s.contains('"') || s.contains('\n')) "\"${s.replace("\"", "\"\"")}\"" else s

    // MARK: - JSON Codecs

    private fun encodePlan(p: WorkoutPlan): JSONObject = JSONObject().apply {
        put("id", p.id)
        put("title", p.title)
        put("warmupSec", p.warmupSec)
        put("cooldownSec", p.cooldownSec)
        put("transitionRestSec", p.transitionRestSec)
        put("exercises", JSONArray().apply {
            p.exercises.forEach { e ->
                put(JSONObject().apply {
                    put("uuid", e.uuid)
                    put("exerciseId", e.exerciseId)
                    put("name", e.name)
                    put("group", e.group)
                    put("sets", e.sets)
                    put("warmupSets", e.warmupSets)
                    put("reps", e.reps)
                    put("weightKg", e.weightKg)
                    put("restSec", e.restSec)
                    put("unilateral", e.unilateral)
                    put("bodyweight", e.bodyweight)
                    put("timed", e.timed)
                    put("targetSec", e.targetSec)
                    put("supersetId", e.supersetId)
                })
            }
        })
    }

    private fun decodePlan(obj: JSONObject): WorkoutPlan {
        val list = mutableListOf<PlannedExercise>()
        obj.optJSONArray("exercises")?.let { arr ->
            for (i in 0 until arr.length()) {
                val e = arr.optJSONObject(i) ?: continue
                list.add(
                    PlannedExercise(
                        uuid = e.optString("uuid", java.util.UUID.randomUUID().toString()),
                        exerciseId = e.optString("exerciseId", "ex_$i"),
                        name = e.optString("name", "Exercise"),
                        group = e.optString("group", "Gym"),
                        sets = e.optInt("sets", 3),
                        warmupSets = e.optInt("warmupSets", 0),
                        reps = e.optInt("reps", 12),
                        weightKg = e.optDouble("weightKg", 0.0),
                        restSec = e.optInt("restSec", 90),
                        unilateral = e.optBoolean("unilateral", false),
                        bodyweight = e.optBoolean("bodyweight", false),
                        timed = e.optBoolean("timed", false),
                        targetSec = e.optInt("targetSec", 0),
                        supersetId = e.optString("supersetId", "")
                    ).normalized()
                )
            }
        }
        return WorkoutPlan(
            id = obj.optString("id", "w_0"),
            title = obj.optString("title", "Workout"),
            warmupSec = obj.optInt("warmupSec", 0),
            cooldownSec = obj.optInt("cooldownSec", 0),
            transitionRestSec = obj.optInt("transitionRestSec", 90),
            exercises = list
        )
    }

    private fun encodeCatalogEx(c: CatalogExercise): JSONObject = JSONObject().apply {
        put("id", c.id)
        put("name", c.name)
        put("group", c.group.raw)
        put("defaultWeightKg", c.defaultWeightKg)
        put("unilateral", c.unilateral)
        put("bodyweight", c.bodyweight)
        put("timed", c.timed)
        put("targetSec", c.targetSec)
    }

    private fun decodeCatalogEx(obj: JSONObject): CatalogExercise = CatalogExercise(
        id = obj.optString("id", "custom"),
        name = obj.optString("name", "Custom"),
        group = MuscleGroup.fromRaw(obj.optString("group", "Full Body")),
        defaultWeightKg = obj.optDouble("defaultWeightKg", 0.0),
        unilateral = obj.optBoolean("unilateral", false),
        bodyweight = obj.optBoolean("bodyweight", false),
        timed = obj.optBoolean("timed", false),
        targetSec = obj.optInt("targetSec", 0),
        isCustom = true
    )

    private fun encodeLog(l: WorkoutLog): JSONObject = JSONObject().apply {
        put("id", l.id)
        put("planId", l.planId)
        put("title", l.title)
        put("startedAt", l.startedAtEpochSec)
        put("durationSec", l.durationSec)
        put("totalSets", l.totalSets)
        put("totalReps", l.totalReps)
        put("totalVolumeKg", l.totalVolumeKg)
        put("unit", l.unit)
        put("sets", JSONArray().apply {
            l.sets.forEach { s ->
                put(JSONObject().apply {
                    put("id", s.id)
                    put("exerciseId", s.exerciseId)
                    put("exerciseName", s.exerciseName)
                    put("setNumber", s.setNumber)
                    put("reps", s.reps)
                    put("weightKg", s.weightKg)
                    put("durationSec", s.durationSec)
                    put("restBeforeSec", s.restBeforeSec)
                    put("bodyweight", s.bodyweight)
                    put("isWarmup", s.isWarmup)
                    put("timed", s.timed)
                })
            }
        })
    }

    private fun decodeLog(obj: JSONObject): WorkoutLog {
        val list = mutableListOf<CompletedSetLog>()
        obj.optJSONArray("sets")?.let { arr ->
            for (i in 0 until arr.length()) {
                val s = arr.optJSONObject(i) ?: continue
                list.add(
                    CompletedSetLog(
                        id = s.optString("id", java.util.UUID.randomUUID().toString()),
                        exerciseId = s.optString("exerciseId", ""),
                        exerciseName = s.optString("exerciseName", ""),
                        setNumber = s.optInt("setNumber", 1),
                        reps = s.optInt("reps", 0),
                        weightKg = s.optDouble("weightKg", 0.0),
                        durationSec = s.optInt("durationSec", 0),
                        restBeforeSec = s.optInt("restBeforeSec", 0),
                        bodyweight = s.optBoolean("bodyweight", false),
                        isWarmup = s.optBoolean("isWarmup", false),
                        timed = s.optBoolean("timed", false)
                    )
                )
            }
        }
        return WorkoutLog(
            id = obj.optString("id", "log"),
            planId = obj.optString("planId", "unknown"),
            title = obj.optString("title", "Workout"),
            startedAtEpochSec = obj.optLong("startedAt", 0L),
            durationSec = obj.optInt("durationSec", 0),
            totalSets = obj.optInt("totalSets", list.size),
            totalReps = obj.optInt("totalReps", 0),
            totalVolumeKg = obj.optDouble("totalVolumeKg", 0.0),
            unit = obj.optString("unit", "kg"),
            sets = list
        )
    }
}
