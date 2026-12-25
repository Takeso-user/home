package pl.sergiuszmalcew.strengthhud.core

import java.util.Locale
import java.util.UUID
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.round

enum class AppLanguage(val raw: String) {
    AUTO("auto"),
    EN("en"),
    DE("de"),
    ES("es"),
    FR("fr"),
    PL("pl"),
    RU("ru");

    fun resolvedCode(): String {
        if (this != AUTO) return raw
        val lang = Locale.getDefault().language.lowercase(Locale.US)
        return when {
            lang.startsWith("de") -> "de"
            lang.startsWith("es") -> "es"
            lang.startsWith("fr") -> "fr"
            lang.startsWith("pl") -> "pl"
            lang.startsWith("ru") -> "ru"
            else -> "en"
        }
    }

    fun bcp47(): String = when (resolvedCode()) {
        "de" -> "de-DE"
        "es" -> "es-ES"
        "fr" -> "fr-FR"
        "pl" -> "pl-PL"
        "ru" -> "ru-RU"
        else -> "en-US"
    }

    companion object {
        fun fromRaw(raw: String?): AppLanguage = entries.firstOrNull { it.raw == raw } ?: AUTO
    }
}

enum class WeightUnitPref(val raw: String) {
    AUTO("auto"),
    KG("kg"),
    LB("lb");

    val isImperial: Boolean
        get() = when (this) {
            KG -> false
            LB -> true
            AUTO -> {
                val c = Locale.getDefault().country.uppercase(Locale.US)
                c == "US" || c == "GB" || c == "LR" || c == "MM"
            }
        }

    val unitLabel: String
        get() = if (isImperial) "lb" else "kg"

    fun kgToDisplay(kg: Double): Double {
        if (kg <= 0.0) return 0.0
        return if (isImperial) {
            round(kg * KG_TO_LB * 2.0) / 2.0
        } else {
            round(kg * 10.0) / 10.0
        }
    }

    fun displayToKg(value: Double): Double {
        if (value <= 0.0) return 0.0
        return if (isImperial) value / KG_TO_LB else value
    }

    fun formatWeight(kg: Double, isBodyweight: Boolean, lang: String = "en"): String {
        if (isBodyweight) {
            return when (lang) {
                "de" -> "EG"
                "es" -> "PC"
                "fr" -> "PDC"
                "ru" -> "Собств."
                "pl" -> "Własny"
                else -> "BW"
            }
        }
        if (kg <= 0.0) return "-- $unitLabel"
        val disp = kgToDisplay(kg)
        return if (abs(round(disp) - disp) < 0.05) {
            "${round(disp).toInt()} $unitLabel"
        } else {
            String.format(Locale.US, "%.1f %s", disp, unitLabel)
        }
    }

    fun formatVolume(totalKg: Double): String {
        val disp = if (isImperial) totalKg * KG_TO_LB else totalKg
        return "${round(disp).toInt()} $unitLabel"
    }

    companion object {
        const val KG_TO_LB = 2.20462
        fun fromRaw(raw: String?): WeightUnitPref = entries.firstOrNull { it.raw == raw } ?: AUTO
    }
}

enum class MuscleGroup(val raw: String) {
    CHEST("Chest"),
    BACK("Back"),
    SHOULDERS("Shoulders"),
    ARMS("Arms"),
    LEGS("Legs"),
    CORE("Core"),
    FULL_BODY("Full Body");

    fun localizedName(lang: String): String = when (lang) {
        "de" -> when (this) {
            CHEST -> "Brust"
            BACK -> "Rücken"
            SHOULDERS -> "Schultern"
            ARMS -> "Arme"
            LEGS -> "Beine"
            CORE -> "Core"
            FULL_BODY -> "Ganzkörper"
        }
        "es" -> when (this) {
            CHEST -> "Pecho"
            BACK -> "Espalda"
            SHOULDERS -> "Hombros"
            ARMS -> "Brazos"
            LEGS -> "Piernas"
            CORE -> "Core"
            FULL_BODY -> "Cuerpo completo"
        }
        "fr" -> when (this) {
            CHEST -> "Pectoraux"
            BACK -> "Dos"
            SHOULDERS -> "Épaules"
            ARMS -> "Bras"
            LEGS -> "Jambes"
            CORE -> "Gainage"
            FULL_BODY -> "Corps entier"
        }
        "ru" -> when (this) {
            CHEST -> "Грудь"
            BACK -> "Спина"
            SHOULDERS -> "Плечи"
            ARMS -> "Руки"
            LEGS -> "Ноги"
            CORE -> "Кор"
            FULL_BODY -> "Функц."
        }
        "pl" -> when (this) {
            CHEST -> "Klatka"
            BACK -> "Plecy"
            SHOULDERS -> "Barki"
            ARMS -> "Ramiona"
            LEGS -> "Nogi"
            CORE -> "Brzuch"
            FULL_BODY -> "Całe ciało"
        }
        else -> raw
    }

    companion object {
        fun fromRaw(raw: String?): MuscleGroup = entries.firstOrNull { it.raw.equals(raw, ignoreCase = true) } ?: FULL_BODY
    }
}

data class CatalogExercise(
    val id: String,
    val name: String,
    val nameRu: String? = null,
    val namePl: String? = null,
    val group: MuscleGroup,
    val defaultWeightKg: Double = 0.0,
    val unilateral: Boolean = false,
    val bodyweight: Boolean = false,
    val timed: Boolean = false,
    val targetSec: Int = 0,
    val isCustom: Boolean = false
) {
    fun localizedName(lang: String): String = when (lang) {
        "ru" -> if (!nameRu.isNullOrBlank()) nameRu else name
        "pl" -> if (!namePl.isNullOrBlank()) namePl else name
        else -> name
    }

    fun toWatchMap(lang: String = "en"): Map<String, Any> = mapOf(
        "id" to id,
        "name" to localizedName(lang),
        "group" to group.localizedName(lang),
        "weight" to defaultWeightKg,
        "uni" to unilateral,
        "bw" to bodyweight,
        "timed" to timed,
        "targetSec" to targetSec
    )
}

data class PlannedExercise(
    val uuid: String = UUID.randomUUID().toString(),
    val exerciseId: String,
    val name: String,
    val group: String = "Gym",
    val sets: Int = 3,
    val warmupSets: Int = 0,
    val reps: Int = 12,
    val weightKg: Double = 0.0,
    val restSec: Int = 90,
    val unilateral: Boolean = false,
    val bodyweight: Boolean = false,
    val timed: Boolean = false,
    val targetSec: Int = 0,
    val supersetId: String = ""
) {
    fun normalized(): PlannedExercise = copy(
        sets = sets.coerceIn(1, 20),
        warmupSets = warmupSets.coerceIn(0, 5),
        reps = reps.coerceIn(1, 100),
        weightKg = max(0.0, weightKg),
        restSec = restSec.coerceIn(0, 600),
        targetSec = if (timed) max(10, if (targetSec > 0) targetSec else 45) else max(0, targetSec)
    )

    fun toWatchMap(): Map<String, Any> {
        val n = normalized()
        return mapOf(
            "id" to n.exerciseId,
            "name" to n.name,
            "group" to n.group,
            "sets" to n.sets,
            "warmupSets" to n.warmupSets,
            "reps" to n.reps,
            "weight" to (round(n.weightKg * 10.0) / 10.0),
            "restSec" to n.restSec,
            "uni" to n.unilateral,
            "bw" to n.bodyweight,
            "timed" to n.timed,
            "targetSec" to n.targetSec,
            "ss" to n.supersetId
        )
    }
}

data class WorkoutPlan(
    val id: String = "w_${System.currentTimeMillis() / 1000}_${(100..999).random()}",
    val title: String,
    val warmupSec: Int = 0,
    val cooldownSec: Int = 0,
    val transitionRestSec: Int = 90,
    val exercises: List<PlannedExercise> = emptyList()
) {
    val estimatedMinutes: Int
        get() {
            var totalSec = max(0, warmupSec) + max(0, cooldownSec)
            if (exercises.size > 1) {
                totalSec += (exercises.size - 1) * max(0, transitionRestSec)
            }
            for (ex in exercises) {
                val totalSets = ex.warmupSets + ex.sets
                val setSec = if (ex.timed) max(10, ex.targetSec) else 40
                totalSec += totalSets * setSec + max(0, totalSets - 1) * ex.restSec
            }
            return max(1, totalSec / 60)
        }

    fun toWatchMap(): Map<String, Any> = mapOf(
        "id" to id,
        "title" to title,
        "warmupSec" to max(0, warmupSec),
        "cooldownSec" to max(0, cooldownSec),
        "transitionRestSec" to max(0, transitionRestSec),
        "exercises" to exercises.map { it.toWatchMap() }
    )
}

data class CompletedSetLog(
    val id: String = UUID.randomUUID().toString(),
    val exerciseId: String,
    val exerciseName: String,
    val setNumber: Int,
    val reps: Int,
    val weightKg: Double,
    val durationSec: Int,
    val restBeforeSec: Int,
    val bodyweight: Boolean = false,
    val isWarmup: Boolean = false,
    val timed: Boolean = false
) {
    val volumeKg: Double
        get() = if (isWarmup || bodyweight || timed || weightKg <= 0.0) 0.0 else weightKg * reps.toDouble()

    /** Epley estimated 1RM for working weighted sets */
    val estimated1RMKg: Double
        get() {
            if (isWarmup || bodyweight || timed || weightKg <= 0.0 || reps <= 0) return 0.0
            if (reps == 1) return weightKg
            return weightKg * (1.0 + reps.toDouble() / 30.0)
        }
}

data class WorkoutLog(
    val id: String,
    val planId: String,
    val title: String,
    val startedAtEpochSec: Long,
    val durationSec: Int,
    val totalSets: Int,
    val totalReps: Int,
    val totalVolumeKg: Double,
    val unit: String = "kg",
    val sets: List<CompletedSetLog>
)

data class VoiceEventFilter(
    val workoutStart: Boolean = true,
    val transition: Boolean = true,
    val setStart: Boolean = true,
    val switchArm: Boolean = true,
    val supersetNext: Boolean = true,
    val restStart: Boolean = true,
    val warn10s: Boolean = true,
    val timerDone: Boolean = true,
    val restMinute: Boolean = true,
    val pauseResume: Boolean = true,
    val workoutDone: Boolean = true
) {
    fun allows(event: String): Boolean = when (event) {
        "workout_start" -> workoutStart
        "transition" -> transition
        "set_start" -> setStart
        "switch_arm" -> switchArm
        "superset_next" -> supersetNext
        "rest_start" -> restStart
        "warn_10s" -> warn10s
        "set_timer_done", "rest_done", "transition_done", "warmup_done", "cooldown_done" -> timerDone
        "rest_minute" -> restMinute
        "pause", "resume" -> pauseResume
        "workout_done" -> workoutDone
        else -> true
    }
}

data class VoiceEventPayload(
    val event: String,
    val exName: String = "",
    val nextEx: String = "",
    val setNum: Int = 0,
    val totalSets: Int = 0,
    val reps: Int = 0,
    val weightKg: Double = 0.0,
    val bodyweight: Boolean = false,
    val unit: String = "kg",
    val restSec: Int = 0,
    val targetSec: Int = 0,
    val isWarmup: Boolean = false,
    val isTimed: Boolean = false,
    val toCooldown: Boolean = false,
    val totalVolumeKg: Double = 0.0,
    val timestamp: Long = 0L,
    val legacyText: String? = null,
    val legacyLang: String? = null
)

data class ExerciseProgressPoint(
    val id: String,
    val dateEpochSec: Long,
    val maxWeightKg: Double,
    val totalVolumeKg: Double,
    val best1RMKg: Double
)

data class ExercisePR(
    val exerciseId: String,
    val exerciseName: String,
    val maxWeightKg: Double,
    val best1RMKg: Double,
    val achievedAtEpochSec: Long
)
