package pl.sergiuszmalcew.strengthhud.core

import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale
import kotlin.math.max
import kotlin.math.min

/**
 * Imports workout plans from:
 * 1) Free-form text (Notes, Telegram, Strong, Hevy, ChatGPT)
 * 2) Binary Garmin `.fit` Workout files (Global Messages 26 & 27)
 * 3) Shared Strength HUD JSON (v2 or legacy v1)
 */
object WorkoutImporter {

    class ImportException(message: String) : Exception(message)

    // MARK: - 1. Smart Text Importer

    fun parseText(
        rawText: String,
        defaultTitle: String = "Imported Workout",
        defaultRestSec: Int = 90
    ): WorkoutPlan {
        val lines = rawText.lines().map { it.trim() }.filter { it.isNotEmpty() }
        if (lines.isEmpty()) throw ImportException("Input is empty")

        var title = defaultTitle
        var warmupSec = 0
        var cooldownSec = 0
        val exercises = mutableListOf<PlannedExercise>()

        lines.forEachIndexed { index, line ->
            val lower = line.lowercase(Locale.ROOT)
            if (index == 0 && !line.contains('x', true) && !line.contains('х', true) && !line.contains('×') &&
                line.length <= 40 && !lower.contains("warmup") && !lower.contains("размин") && !lower.contains("rozgrz")
            ) {
                title = line.trim('#', ':', '*', ' ', '-')
                return@forEachIndexed
            }

            if (lower.contains("warmup") || lower.contains("warm-up") || lower.contains("размин") || lower.contains("rozgrz")) {
                Regex("""(\d+)\s*(m|min|мин)""").find(lower)?.groupValues?.get(1)?.toIntOrNull()?.let { mins ->
                    warmupSec = mins * 60
                    return@forEachIndexed
                }
            }
            if (lower.contains("cooldown") || lower.contains("cool-down") || lower.contains("замин") || lower.contains("schłod")) {
                Regex("""(\d+)\s*(m|min|мин)""").find(lower)?.groupValues?.get(1)?.toIntOrNull()?.let { mins ->
                    cooldownSec = mins * 60
                    return@forEachIndexed
                }
            }

            parseExerciseLine(line, defaultRestSec)?.let { exercises.add(it) }
        }

        if (exercises.isEmpty()) throw ImportException("No exercises detected")

        return WorkoutPlan(
            title = title.ifBlank { defaultTitle },
            warmupSec = warmupSec,
            cooldownSec = cooldownSec,
            transitionRestSec = 90,
            exercises = exercises
        )
    }

    private fun parseExerciseLine(rawLine: String, defaultRestSec: Int): PlannedExercise? {
        var line = rawLine.trim('•', '-', '*', ' ')
        var supersetId = ""

        val ssPrefix = Regex("""^([A-Za-z])\d+[.):]\s*""").find(line)
        val ssTag = Regex("""\bSS\s*([A-Za-z])\b""", RegexOption.IGNORE_CASE).find(line)
        when {
            ssPrefix != null -> {
                supersetId = ssPrefix.groupValues[1].uppercase(Locale.US)
                line = line.removeRange(ssPrefix.range)
            }
            ssTag != null -> {
                supersetId = ssTag.groupValues[1].uppercase(Locale.US)
                line = line.removeRange(ssTag.range)
            }
            else -> {
                line = line.replace(Regex("""^\d+[.)]\s*"""), "")
            }
        }

        val srMatch = Regex("""(\d{1,2})\s*[xх×XХ]\s*(\d{1,3})\s*(s|sec|сек)?""").find(line) ?: return null
        val sets = srMatch.groupValues[1].toIntOrNull() ?: 3
        val countVal = srMatch.groupValues[2].toIntOrNull() ?: 10
        val isTimed = srMatch.groupValues[3].isNotEmpty()

        val namePart = line.substring(0, srMatch.range.first)
            .trim(' ', ':', '-', '–', '—', '|', ',', '(')
            .ifBlank { "Exercise" }

        val lower = line.lowercase(Locale.ROOT)
        var weightKg = 0.0
        var isBw = lower.contains("bw") || lower.contains("bodyweight") || lower.contains("собств") || lower.contains("własny")

        if (!isBw) {
            val kgMatch = Regex("""(\d+(?:[.,]\d+)?)\s*(kg|кг)""").find(lower)
            val lbMatch = Regex("""(\d+(?:[.,]\d+)?)\s*(lb|lbs)""").find(lower)
            when {
                kgMatch != null -> weightKg = kgMatch.groupValues[1].replace(',', '.').toDoubleOrNull() ?: 0.0
                lbMatch != null -> {
                    val lb = lbMatch.groupValues[1].replace(',', '.').toDoubleOrNull() ?: 0.0
                    weightKg = lb / WeightUnitPref.KG_TO_LB
                }
            }
        }

        var restSec = defaultRestSec
        Regex("""(?:rest|отд(?:ых)?|przerwa)\s*[:=]?\s*(\d+)\s*(?:s|sec|сек|с)?""").find(lower)
            ?.groupValues?.get(1)?.toIntOrNull()?.let { r ->
                restSec = if (r <= 10) r * 60 else r
            }

        val isUni = lower.contains("1-arm") || lower.contains("1 arm") || lower.contains("2 arms") ||
            lower.contains("одной рук") || lower.contains("1 р.") || lower.contains("1 ręk")

        val cat = matchCatalog(namePart)
        if (weightKg == 0.0 && !isBw && cat != null) {
            isBw = cat.bodyweight
            weightKg = cat.defaultWeightKg
        }

        return PlannedExercise(
            exerciseId = cat?.id ?: slugify(namePart),
            name = namePart.take(28),
            group = cat?.group?.raw ?: "Gym",
            sets = sets,
            warmupSets = 0,
            reps = if (isTimed) 1 else countVal,
            weightKg = if (isBw) 0.0 else weightKg,
            restSec = restSec,
            unilateral = isUni || (cat?.unilateral ?: false),
            bodyweight = isBw,
            timed = isTimed || (cat?.timed ?: false),
            targetSec = if (isTimed) countVal else (cat?.targetSec ?: 0),
            supersetId = supersetId
        ).normalized()
    }

    // MARK: - 2. Binary Garmin .FIT Workout File Parser (Global Msg 26 & 27)

    private data class FitFieldDef(val num: Int, val size: Int, val baseType: Int)
    private data class FitLocalDef(val globalNum: Int, val bigEndian: Boolean, val fields: List<FitFieldDef>)
    private data class RawFitStep(
        var name: String = "",
        var notes: String = "",
        var durationType: Int = 0,
        var durationValue: Long = 0L,
        var intensity: Int = 0,
        var targetType: Int = 0,
        var exerciseCategory: Int = 0xFFFF
    )

    fun parseFitWorkout(bytes: ByteArray): WorkoutPlan {
        if (bytes.size < 14) throw ImportException("Invalid FIT file")
        val headerSize = bytes[0].toInt() and 0xFF
        if (headerSize < 12 || bytes.size <= headerSize) throw ImportException("Invalid FIT header")
        if (bytes[8].toInt() != 0x2E || bytes[9].toInt() != 0x46 || bytes[10].toInt() != 0x49 || bytes[11].toInt() != 0x54) {
            throw ImportException("Missing .FIT signature")
        }

        val dataSize = ((bytes[4].toInt() and 0xFF) or
            ((bytes[5].toInt() and 0xFF) shl 8) or
            ((bytes[6].toInt() and 0xFF) shl 16) or
            ((bytes[7].toInt() and 0xFF) shl 24))
        val dataEnd = min(bytes.size, headerSize + dataSize)

        var pos = headerSize
        val localDefs = mutableMapOf<Int, FitLocalDef>()
        var workoutTitle = "Garmin FIT Workout"
        val steps = mutableListOf<RawFitStep>()

        while (pos < dataEnd) {
            val header = bytes[pos++].toInt() and 0xFF
            if ((header and 0x80) != 0) break

            val isDef = (header and 0x40) != 0
            val hasDev = (header and 0x20) != 0
            val localType = header and 0x0F

            if (isDef) {
                if (pos + 5 > dataEnd) break
                val bigEndian = (bytes[pos + 1].toInt() and 0xFF) == 1
                val globalNum = if (bigEndian) {
                    ((bytes[pos + 2].toInt() and 0xFF) shl 8) or (bytes[pos + 3].toInt() and 0xFF)
                } else {
                    (bytes[pos + 2].toInt() and 0xFF) or ((bytes[pos + 3].toInt() and 0xFF) shl 8)
                }
                val numFields = bytes[pos + 4].toInt() and 0xFF
                pos += 5

                val fields = mutableListOf<FitFieldDef>()
                for (i in 0 until numFields) {
                    if (pos + 3 > dataEnd) break
                    fields.add(
                        FitFieldDef(
                            bytes[pos].toInt() and 0xFF,
                            bytes[pos + 1].toInt() and 0xFF,
                            bytes[pos + 2].toInt() and 0xFF
                        )
                    )
                    pos += 3
                }
                if (hasDev && pos < dataEnd) {
                    val devCount = bytes[pos].toInt() and 0xFF
                    pos += 1 + devCount * 3
                }
                localDefs[localType] = FitLocalDef(globalNum, bigEndian, fields)
            } else {
                val def = localDefs[localType] ?: break
                val step = RawFitStep()
                var wktName: String? = null

                for (f in def.fields) {
                    if (pos + f.size > dataEnd) {
                        pos = dataEnd
                        break
                    }
                    val slice = bytes.copyOfRange(pos, pos + f.size)
                    pos += f.size

                    if (def.globalNum == 26 && f.num == 8) {
                        wktName = decodeFitString(slice)
                    } else if (def.globalNum == 27) {
                        when (f.num) {
                            0 -> step.name = decodeFitString(slice) ?: ""
                            1 -> step.durationType = slice.firstOrNull()?.let { it.toInt() and 0xFF } ?: 0
                            2 -> step.durationValue = decodeUInt32(slice, def.bigEndian)
                            3 -> step.targetType = slice.firstOrNull()?.let { it.toInt() and 0xFF } ?: 0
                            7 -> step.intensity = slice.firstOrNull()?.let { it.toInt() and 0xFF } ?: 0
                            8 -> step.notes = decodeFitString(slice) ?: ""
                            10 -> step.exerciseCategory = decodeUInt16(slice, def.bigEndian)
                        }
                    }
                }

                if (def.globalNum == 26 && !wktName.isNullOrBlank()) {
                    workoutTitle = wktName
                } else if (def.globalNum == 27) {
                    steps.add(step)
                }
            }
        }

        var warmupSec = 0
        var cooldownSec = 0
        val exercises = mutableListOf<PlannedExercise>()

        for (s in steps) {
            if (s.intensity == 2 && s.durationType == 0) {
                warmupSec += (s.durationValue / 1000L).toInt()
                continue
            }
            if (s.intensity == 3 && s.durationType == 0) {
                cooldownSec += (s.durationValue / 1000L).toInt()
                continue
            }
            if (s.durationType == 6) {
                if (exercises.isNotEmpty() && s.durationValue < steps.size) {
                    val last = exercises.last()
                    val repSets = (if (s.targetType > 1) s.targetType else 3).coerceIn(2, 10)
                    exercises[exercises.lastIndex] = last.copy(sets = repSets)
                }
                continue
            }
            if (s.intensity == 1) {
                if (exercises.isNotEmpty() && s.durationType == 0 && s.durationValue > 0) {
                    val last = exercises.last()
                    exercises[exercises.lastIndex] = last.copy(restSec = max(15, (s.durationValue / 1000L).toInt()))
                }
                continue
            }

            val rawName = when {
                s.name.isNotBlank() -> s.name
                s.notes.isNotBlank() -> s.notes
                else -> fitCategoryName(s.exerciseCategory)
            }
            val isReps = s.durationType == 29
            val isTimed = s.durationType == 0 && s.durationValue > 0
            val reps = if (isReps) max(1, s.durationValue.toInt()) else 12
            val targetSec = if (isTimed) max(10, (s.durationValue / 1000L).toInt()) else 0
            val cat = matchCatalog(rawName)

            exercises.add(
                PlannedExercise(
                    exerciseId = cat?.id ?: slugify(rawName),
                    name = rawName.take(28),
                    group = cat?.group?.raw ?: "Gym",
                    sets = 3,
                    reps = if (isTimed) 1 else reps,
                    weightKg = cat?.defaultWeightKg ?: 0.0,
                    restSec = 90,
                    unilateral = cat?.unilateral ?: false,
                    bodyweight = cat?.bodyweight ?: false,
                    timed = isTimed,
                    targetSec = targetSec
                ).normalized()
            )
        }

        if (exercises.isEmpty()) throw ImportException("No exercises found in FIT file")
        return WorkoutPlan(
            title = workoutTitle,
            warmupSec = warmupSec,
            cooldownSec = cooldownSec,
            transitionRestSec = 90,
            exercises = exercises
        )
    }

    // MARK: - 3. Shared JSON & Cloud URL Importer (v2, legacy v1, single plan, or JSON array)

    fun resolveCloudDownloadUrl(rawUrl: String): String {
        val trimmed = rawUrl.trim()
        if (trimmed.isEmpty()) return ""

        Regex("""drive\.google\.com/file/d/([A-Za-z0-9_-]+)""").find(trimmed)?.groupValues?.get(1)?.let { id ->
            return "https://drive.google.com/uc?export=download&id=$id"
        }
        Regex("""drive\.google\.com/(?:open|uc)\?(?:[^#]*&)?id=([A-Za-z0-9_-]+)""").find(trimmed)?.groupValues?.get(1)?.let { id ->
            return "https://drive.google.com/uc?export=download&id=$id"
        }
        if (trimmed.contains("dropbox.com/")) {
            return when {
                trimmed.contains("dl=0") -> trimmed.replace("dl=0", "dl=1")
                !trimmed.contains("dl=1") -> trimmed + (if (trimmed.contains("?")) "&dl=1" else "?dl=1")
                else -> trimmed
            }
        }
        if (trimmed.contains("github.com/") && trimmed.contains("/blob/")) {
            return trimmed
                .replace("https://github.com/", "https://raw.githubusercontent.com/")
                .replace("/blob/", "/")
        }
        return trimmed
    }

    fun parseAutoBytes(bytes: ByteArray): List<WorkoutPlan> {
        val isFit = bytes.size >= 12 &&
            bytes[8].toInt() == 0x2E && bytes[9].toInt() == 0x46 && bytes[10].toInt() == 0x49 && bytes[11].toInt() == 0x54
        if (isFit) return listOf(parseFitWorkout(bytes))
        val text = String(bytes, Charsets.UTF_8).trim()
        if (text.startsWith("{") || text.startsWith("[")) {
            return parseJsonBundle(text)
        }
        return listOf(parseText(text))
    }

    fun parseJsonBundle(jsonText: String): List<WorkoutPlan> {
        val trimmed = jsonText.trim()
        if (trimmed.startsWith("[")) {
            val arr = try {
                JSONArray(trimmed)
            } catch (_: Exception) {
                throw ImportException("Invalid JSON format")
            }
            val list = mutableListOf<WorkoutPlan>()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                parsePlanJson(obj, emptyMap(), 90)?.let { list.add(it) }
            }
            if (list.isEmpty()) throw ImportException("No exercises detected in JSON")
            return list
        }

        val root = try {
            JSONObject(trimmed)
        } catch (_: Exception) {
            throw ImportException("Invalid JSON format")
        }

        val catById = mutableMapOf<String, JSONObject>()
        root.optJSONArray("catalog")?.let { arr ->
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val id = obj.optString("id", "")
                if (id.isNotEmpty()) catById[id] = obj
            }
        }

        val defaultRest = root.optInt("defaultRestSec", 90)
        val plans = mutableListOf<WorkoutPlan>()

        val workoutsArr = root.optJSONArray("workouts")
        if (workoutsArr != null) {
            for (i in 0 until workoutsArr.length()) {
                val obj = workoutsArr.optJSONObject(i) ?: continue
                parsePlanJson(obj, catById, defaultRest)?.let { plans.add(it) }
            }
        } else {
            val daysObj = root.optJSONObject("days")
            if (daysObj != null) {
                val keys = daysObj.keys().asSequence().toList().sorted()
                for (key in keys) {
                    val day = daysObj.optJSONObject(key) ?: continue
                    if (!day.has("id")) day.put("id", key)
                    parsePlanJson(day, catById, defaultRest)?.let { plans.add(it) }
                }
            } else if (root.optJSONArray("exercises") != null) {
                parsePlanJson(root, catById, defaultRest)?.let { plans.add(it) }
            }
        }

        if (plans.isEmpty()) throw ImportException("No exercises detected in JSON")
        return plans
    }

    private fun parsePlanJson(
        obj: JSONObject,
        catById: Map<String, JSONObject>,
        defaultRest: Int
    ): WorkoutPlan? {
        val exArr = obj.optJSONArray("exercises") ?: return null
        if (exArr.length() == 0) return null

        val id = obj.optString("id", "imp_${(1000..9999).random()}")
        val title = obj.optString("title", id)
        val warmup = obj.optInt("warmupSec", 0)
        val cooldown = obj.optInt("cooldownSec", 0)
        val trans = obj.optInt("transitionRestSec", 90)

        val list = mutableListOf<PlannedExercise>()
        for (i in 0 until exArr.length()) {
            val ex = exArr.optJSONObject(i) ?: continue
            val exId = ex.optString("id", "ex_$i")
            val cat = catById[exId]
            val name = ex.optString("name", "").ifEmpty { cat?.optString("name", exId) ?: exId }
            val group = ex.optString("group", "").ifEmpty { cat?.optString("group", "Gym") ?: "Gym" }
            val sets = ex.optInt("sets", 3)
            val wu = ex.optInt("warmupSets", 0)
            val reps = if (ex.has("reps")) ex.optInt("reps", 12) else ex.optInt("targetReps", 12)
            val weight = if (ex.has("weight")) ex.optDouble("weight", 0.0) else (cat?.optDouble("weight", 0.0) ?: 0.0)
            val rest = ex.optInt("restSec", defaultRest)
            val uni = ex.optBoolean("uni", ex.optBoolean("unilateral", cat?.optBoolean("uni", false) ?: false))
            val bw = ex.optBoolean("bw", ex.optBoolean("bodyweight", cat?.optBoolean("bw", false) ?: false))
            val timed = ex.optBoolean("timed", cat?.optBoolean("timed", false) ?: false)
            val targetSec = ex.optInt("targetSec", cat?.optInt("targetSec", 0) ?: 0)
            val ss = ex.optString("ss", "").ifEmpty { ex.optString("supersetId", "") }

            list.add(
                PlannedExercise(
                    exerciseId = exId,
                    name = name,
                    group = group,
                    sets = sets,
                    warmupSets = wu,
                    reps = reps,
                    weightKg = weight,
                    restSec = rest,
                    unilateral = uni,
                    bodyweight = bw,
                    timed = timed,
                    targetSec = targetSec,
                    supersetId = ss
                ).normalized()
            )
        }

        return WorkoutPlan(id, title, warmup, cooldown, trans, list)
    }

    // MARK: - Helpers

    private fun matchCatalog(name: String): CatalogExercise? {
        val q = name.lowercase(Locale.ROOT)
        return BuiltInCatalog.exercises.firstOrNull { ex ->
            ex.name.lowercase(Locale.ROOT).contains(q) ||
                q.contains(ex.name.lowercase(Locale.ROOT)) ||
                (ex.nameRu?.lowercase(Locale.ROOT)?.contains(q) == true) ||
                (ex.namePl?.lowercase(Locale.ROOT)?.contains(q) == true)
        }
    }

    private fun slugify(text: String): String {
        val cleaned = text.lowercase(Locale.US).replace(Regex("[^a-z0-9]+"), "_").trim('_')
        return cleaned.ifEmpty { "custom_ex" }.take(24)
    }

    private fun fitCategoryName(cat: Int): String = when (cat) {
        0 -> "Bench Press"
        2 -> "Core"
        6 -> "Deadlift"
        7 -> "Curl"
        12 -> "Lateral Raise"
        13 -> "Leg Curl"
        14 -> "Leg Raise"
        15 -> "Lunge"
        19 -> "Plank"
        21 -> "Pull-Up"
        22 -> "Push-Up"
        23 -> "Row"
        24 -> "Shoulder Press"
        28 -> "Squat"
        30 -> "Triceps Extension"
        else -> "Strength Exercise"
    }

    private fun decodeFitString(bytes: ByteArray): String? {
        val zeroIdx = bytes.indexOf(0.toByte())
        val len = if (zeroIdx >= 0) zeroIdx else bytes.size
        if (len == 0) return null
        return String(bytes, 0, len, Charsets.UTF_8).trim()
    }

    private fun decodeUInt16(bytes: ByteArray, bigEndian: Boolean): Int {
        if (bytes.size < 2) return 0xFFFF
        return if (bigEndian) {
            ((bytes[0].toInt() and 0xFF) shl 8) or (bytes[1].toInt() and 0xFF)
        } else {
            (bytes[0].toInt() and 0xFF) or ((bytes[1].toInt() and 0xFF) shl 8)
        }
    }

    private fun decodeUInt32(bytes: ByteArray, bigEndian: Boolean): Long {
        if (bytes.size < 4) return 0L
        return if (bigEndian) {
            ((bytes[0].toLong() and 0xFF) shl 24) or
                ((bytes[1].toLong() and 0xFF) shl 16) or
                ((bytes[2].toLong() and 0xFF) shl 8) or
                (bytes[3].toLong() and 0xFF)
        } else {
            (bytes[0].toLong() and 0xFF) or
                ((bytes[1].toLong() and 0xFF) shl 8) or
                ((bytes[2].toLong() and 0xFF) shl 16) or
                ((bytes[3].toLong() and 0xFF) shl 24)
        }
    }
}
