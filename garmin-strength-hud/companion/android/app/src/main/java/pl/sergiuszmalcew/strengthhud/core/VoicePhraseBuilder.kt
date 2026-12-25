package pl.sergiuszmalcew.strengthhud.core

import java.util.Locale
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.round

/**
 * Voice Coach 2.0: converts compact Protocol v2 `voice_event` payloads into natural
 * localized coaching phrases in EN, DE, ES, FR, PL, and RU (parity with iOS VoicePhraseBuilder.swift).
 */
object VoicePhraseBuilder {

    data class SpokenPhrase(val text: String, val bcp47: String)

    fun buildPhrase(
        payload: VoiceEventPayload,
        language: AppLanguage,
        unitOverride: WeightUnitPref? = null
    ): SpokenPhrase {
        if (!payload.legacyText.isNullOrBlank()) {
            return SpokenPhrase(payload.legacyText, payload.legacyLang ?: language.bcp47())
        }

        val lang = language.resolvedCode()
        val bcp47 = language.bcp47()
        val useLb = unitOverride?.isImperial ?: (payload.unit.lowercase(Locale.US) == "lb")

        val text = when (lang) {
            "de" -> buildGerman(payload, useLb)
            "es" -> buildSpanish(payload, useLb)
            "fr" -> buildFrench(payload, useLb)
            "ru" -> buildRussian(payload, useLb)
            "pl" -> buildPolish(payload, useLb)
            else -> buildEnglish(payload, useLb)
        }
        return SpokenPhrase(text, bcp47)
    }

    private fun buildEnglish(p: VoiceEventPayload, useLb: Boolean): String = when (p.event) {
        "workout_start" -> when {
            p.targetSec > 0 -> "Starting ${p.exName}. Warm-up ${max(1, p.targetSec / 60)} minutes."
            p.nextEx.isNotEmpty() -> "Starting ${p.exName}. First exercise: ${p.nextEx}."
            else -> "Starting ${p.exName.ifEmpty { "workout" }}."
        }
        "transition" -> if (p.toCooldown) {
            "All exercises done. ${durEn(p.restSec)} transition to cool-down."
        } else {
            val goal = if (p.isTimed && p.targetSec > 0) "of ${durEn(p.targetSec)}" else "of ${p.reps} reps"
            val w = weightEn(p.weightKg, p.bodyweight, useLb)
            "Next exercise: ${p.exName}, ${p.totalSets} sets $goal${if (w.isNotEmpty()) ", $w" else ""}."
        }
        "set_start" -> {
            val kind = if (p.isWarmup) "Warm-up set" else "Set"
            if (p.isTimed && p.targetSec > 0) "$kind ${p.setNum} of ${p.totalSets}. ${p.exName}, hold ${durEn(p.targetSec)}."
            else "$kind ${p.setNum} of ${p.totalSets}. ${p.exName}."
        }
        "switch_arm" -> "Switch sides. Second arm, no rest."
        "superset_next" -> "Superset next: ${p.exName}, set ${p.setNum} of ${p.totalSets}."
        "rest_start" -> "Set ${p.setNum} complete. Rest ${durEn(p.restSec)}. Next: set ${p.setNum + 1} of ${p.totalSets}."
        "warn_10s" -> when {
            p.isTimed -> "10 seconds left. Hold strong."
            p.setNum > 0 && p.totalSets > 0 -> "10 seconds left. Get ready for set ${p.setNum} of ${p.totalSets}."
            else -> "10 seconds remaining."
        }
        "set_timer_done" -> "Time is up. Set complete."
        "rest_done" -> "Rest complete. Start set ${p.setNum} of ${p.totalSets}."
        "transition_done" -> "Transition complete. Begin ${p.exName}."
        "warmup_done" -> "Warm-up complete."
        "cooldown_done" -> "Cool-down complete."
        "rest_minute" -> "Rest ${max(1, p.restSec / 60)} minutes."
        "pause" -> "Workout paused."
        "resume" -> "Resuming workout."
        "workout_done" -> "Workout finished. ${p.totalSets} sets completed. Total volume ${volEn(p.totalVolumeKg, useLb)}."
        else -> p.exName.ifEmpty { p.event }
    }

    private fun buildRussian(p: VoiceEventPayload, useLb: Boolean): String = when (p.event) {
        "workout_start" -> when {
            p.targetSec > 0 -> "Начинаем тренировку. ${p.exName}. Разминка ${max(1, p.targetSec / 60)} минут."
            p.nextEx.isNotEmpty() -> "Начинаем тренировку. ${p.exName}. Первое упражнение: ${p.nextEx}."
            else -> "Начинаем тренировку."
        }
        "transition" -> if (p.toCooldown) {
            "Все упражнения выполнены. Переход ${durRu(p.restSec)} к заминке."
        } else {
            val goal = if (p.isTimed && p.targetSec > 0) durRu(p.targetSec) else "${p.reps}"
            val w = weightRu(p.weightKg, p.bodyweight, useLb)
            "Переход ${durRu(p.restSec)}. Следующее: ${p.exName}, ${p.totalSets} по $goal${if (w.isNotEmpty()) ", $w" else ""}."
        }
        "set_start" -> {
            val kind = if (p.isWarmup) "Разминочный подход" else "Подход"
            if (p.isTimed && p.targetSec > 0) "$kind ${p.setNum} из ${p.totalSets}. ${p.exName}, ${durRu(p.targetSec)}."
            else "$kind ${p.setNum} из ${p.totalSets}. ${p.exName}."
        }
        "switch_arm" -> "Смена руки. Вторая сторона без паузы."
        "superset_next" -> "Суперсет: ${p.exName}, подход ${p.setNum} из ${p.totalSets}."
        "rest_start" -> "Подход ${p.setNum} завершён. Отдых ${durRu(p.restSec)}. Далее подход ${p.setNum + 1} из ${p.totalSets}."
        "warn_10s" -> when {
            p.isTimed -> "Осталось 10 секунд. Держи!"
            p.setNum > 0 && p.totalSets > 0 -> "Осталось 10 секунд. Готовься к подходу ${p.setNum} из ${p.totalSets}."
            else -> "Осталось 10 секунд."
        }
        "set_timer_done" -> "Время вышло. Подход завершён."
        "rest_done" -> "Отдых окончен. Подход ${p.setNum} из ${p.totalSets}."
        "transition_done" -> "Переход окончен. Начинаем ${p.exName}."
        "warmup_done" -> "Разминка окончена."
        "cooldown_done" -> "Заминка окончена."
        "rest_minute" -> "Отдых ${max(1, p.restSec / 60)} минут."
        "pause" -> "Пауза."
        "resume" -> "Продолжаем тренировку."
        "workout_done" -> "Тренировка завершена. Выполнено подходов: ${p.totalSets}. Тоннаж ${volRu(p.totalVolumeKg, useLb)}."
        else -> p.exName.ifEmpty { p.event }
    }

    private fun buildPolish(p: VoiceEventPayload, useLb: Boolean): String = when (p.event) {
        "workout_start" -> when {
            p.targetSec > 0 -> "Zaczynamy ${p.exName}. Rozgrzewka ${max(1, p.targetSec / 60)} minut."
            p.nextEx.isNotEmpty() -> "Zaczynamy ${p.exName}. Pierwsze ćwiczenie: ${p.nextEx}."
            else -> "Zaczynamy trening."
        }
        "transition" -> if (p.toCooldown) {
            "Wszystkie ćwiczenia ukończone. Przejście ${durPl(p.restSec)} do schłodzenia."
        } else {
            val goal = if (p.isTimed && p.targetSec > 0) durPl(p.targetSec) else "${p.reps}"
            val w = weightPl(p.weightKg, p.bodyweight, useLb)
            "Następne ćwiczenie: ${p.exName}, ${p.totalSets} serie po $goal${if (w.isNotEmpty()) ", $w" else ""}."
        }
        "set_start" -> {
            val kind = if (p.isWarmup) "Seria rozgrzewkowa" else "Seria"
            if (p.isTimed && p.targetSec > 0) "$kind ${p.setNum} z ${p.totalSets}. ${p.exName}, ${durPl(p.targetSec)}."
            else "$kind ${p.setNum} z ${p.totalSets}. ${p.exName}."
        }
        "switch_arm" -> "Zmiana ręki. Druga strona bez przerwy."
        "superset_next" -> "Superseria: ${p.exName}, seria ${p.setNum} z ${p.totalSets}."
        "rest_start" -> "Seria ${p.setNum} zakończona. Przerwa ${durPl(p.restSec)}. Kolejna seria ${p.setNum + 1} z ${p.totalSets}."
        "warn_10s" -> when {
            p.isTimed -> "Zostało 10 sekund. Trzymaj!"
            p.setNum > 0 && p.totalSets > 0 -> "Zostało 10 sekund. Przygotuj się do serii ${p.setNum} z ${p.totalSets}."
            else -> "Zostało 10 sekund."
        }
        "set_timer_done" -> "Czas minął. Seria zakończona."
        "rest_done" -> "Koniec przerwy. Seria ${p.setNum} z ${p.totalSets}."
        "transition_done" -> "Koniec przejścia. Zaczynamy ${p.exName}."
        "warmup_done" -> "Rozgrzewka zakończona."
        "cooldown_done" -> "Schłodzenie zakończone."
        "rest_minute" -> "Przerwa ${max(1, p.restSec / 60)} minut."
        "pause" -> "Pauza."
        "resume" -> "Wznawiamy trening."
        "workout_done" -> "Trening zakończony. Wykonano ${p.totalSets} serii. Objętość ${volPl(p.totalVolumeKg, useLb)}."
        else -> p.exName.ifEmpty { p.event }
    }

    private fun buildGerman(p: VoiceEventPayload, useLb: Boolean): String = when (p.event) {
        "workout_start" -> when {
            p.targetSec > 0 -> "Starte ${p.exName}. Aufwärmen ${max(1, p.targetSec / 60)} Minuten."
            p.nextEx.isNotEmpty() -> "Starte ${p.exName}. Erste Übung: ${p.nextEx}."
            else -> "Starte ${p.exName.ifEmpty { "Training" }}."
        }
        "transition" -> if (p.toCooldown) {
            "Alle Übungen geschafft. ${durDe(p.restSec)} Übergang zum Cooldown."
        } else {
            val goal = if (p.isTimed && p.targetSec > 0) "à ${durDe(p.targetSec)}" else "à ${p.reps} Wiederholungen"
            val w = weightDe(p.weightKg, p.bodyweight, useLb)
            "Nächste Übung: ${p.exName}, ${p.totalSets} Sätze $goal${if (w.isNotEmpty()) ", $w" else ""}."
        }
        "set_start" -> {
            val kind = if (p.isWarmup) "Aufwärmsatz" else "Satz"
            if (p.isTimed && p.targetSec > 0) "$kind ${p.setNum} von ${p.totalSets}. ${p.exName}, ${durDe(p.targetSec)} halten."
            else "$kind ${p.setNum} von ${p.totalSets}. ${p.exName}."
        }
        "switch_arm" -> "Seite wechseln. Zweiter Arm, ohne Pause."
        "superset_next" -> "Supersatz weiter: ${p.exName}, Satz ${p.setNum} von ${p.totalSets}."
        "rest_start" -> "Satz ${p.setNum} geschafft. Pause ${durDe(p.restSec)}. Als Nächstes Satz ${p.setNum + 1} von ${p.totalSets}."
        "warn_10s" -> when {
            p.isTimed -> "Noch 10 Sekunden. Durchhalten!"
            p.setNum > 0 && p.totalSets > 0 -> "Noch 10 Sekunden. Bereit für Satz ${p.setNum} von ${p.totalSets}."
            else -> "Noch 10 Sekunden."
        }
        "set_timer_done" -> "Zeit um. Satz beendet."
        "rest_done" -> "Pause vorbei. Starte Satz ${p.setNum} von ${p.totalSets}."
        "transition_done" -> "Übergang vorbei. Starte ${p.exName}."
        "warmup_done" -> "Aufwärmen beendet."
        "cooldown_done" -> "Cooldown beendet."
        "rest_minute" -> "Pause ${max(1, p.restSec / 60)} Minuten."
        "pause" -> "Training pausiert."
        "resume" -> "Training fortgesetzt."
        "workout_done" -> "Training beendet. ${p.totalSets} Sätze absolviert. Gesamtvolumen ${volDe(p.totalVolumeKg, useLb)}."
        else -> p.exName.ifEmpty { p.event }
    }

    private fun buildSpanish(p: VoiceEventPayload, useLb: Boolean): String = when (p.event) {
        "workout_start" -> when {
            p.targetSec > 0 -> "Iniciando ${p.exName}. Calentamiento ${max(1, p.targetSec / 60)} minutos."
            p.nextEx.isNotEmpty() -> "Iniciando ${p.exName}. Primer ejercicio: ${p.nextEx}."
            else -> "Iniciando ${p.exName.ifEmpty { "entrenamiento" }}."
        }
        "transition" -> if (p.toCooldown) {
            "Todos los ejercicios completados. ${durEs(p.restSec)} hacia el enfriamiento."
        } else {
            val goal = if (p.isTimed && p.targetSec > 0) "de ${durEs(p.targetSec)}" else "de ${p.reps} repeticiones"
            val w = weightEs(p.weightKg, p.bodyweight, useLb)
            "Siguiente ejercicio: ${p.exName}, ${p.totalSets} series $goal${if (w.isNotEmpty()) ", $w" else ""}."
        }
        "set_start" -> {
            val kind = if (p.isWarmup) "Serie de calentamiento" else "Serie"
            if (p.isTimed && p.targetSec > 0) "$kind ${p.setNum} de ${p.totalSets}. ${p.exName}, mantén ${durEs(p.targetSec)}."
            else "$kind ${p.setNum} de ${p.totalSets}. ${p.exName}."
        }
        "switch_arm" -> "Cambia de lado. Segundo brazo, sin descanso."
        "superset_next" -> "Superserie siguiente: ${p.exName}, serie ${p.setNum} de ${p.totalSets}."
        "rest_start" -> "Serie ${p.setNum} completada. Descansa ${durEs(p.restSec)}. Siguiente: serie ${p.setNum + 1} de ${p.totalSets}."
        "warn_10s" -> when {
            p.isTimed -> "Quedan 10 segundos. ¡Aguanta!"
            p.setNum > 0 && p.totalSets > 0 -> "Quedan 10 segundos. Prepárate para la serie ${p.setNum} de ${p.totalSets}."
            else -> "Quedan 10 segundos."
        }
        "set_timer_done" -> "Tiempo cumplido. Serie terminada."
        "rest_done" -> "Descanso terminado. Empieza la serie ${p.setNum} de ${p.totalSets}."
        "transition_done" -> "Transición terminada. Empieza ${p.exName}."
        "warmup_done" -> "Calentamiento terminado."
        "cooldown_done" -> "Enfriamiento terminado."
        "rest_minute" -> "Descanso ${max(1, p.restSec / 60)} minutos."
        "pause" -> "Entrenamiento en pausa."
        "resume" -> "Reanudando entrenamiento."
        "workout_done" -> "Entrenamiento finalizado. ${p.totalSets} series completadas. Volumen total ${volEs(p.totalVolumeKg, useLb)}."
        else -> p.exName.ifEmpty { p.event }
    }

    private fun buildFrench(p: VoiceEventPayload, useLb: Boolean): String = when (p.event) {
        "workout_start" -> when {
            p.targetSec > 0 -> "Début de ${p.exName}. Échauffement ${max(1, p.targetSec / 60)} minutes."
            p.nextEx.isNotEmpty() -> "Début de ${p.exName}. Premier exercice : ${p.nextEx}."
            else -> "Début de ${p.exName.ifEmpty { "la séance" }}."
        }
        "transition" -> if (p.toCooldown) {
            "Tous les exercices sont terminés. ${durFr(p.restSec)} vers le retour au calme."
        } else {
            val goal = if (p.isTimed && p.targetSec > 0) "de ${durFr(p.targetSec)}" else "de ${p.reps} répétitions"
            val w = weightFr(p.weightKg, p.bodyweight, useLb)
            "Exercice suivant : ${p.exName}, ${p.totalSets} séries $goal${if (w.isNotEmpty()) ", $w" else ""}."
        }
        "set_start" -> {
            val kind = if (p.isWarmup) "Série d'échauffement" else "Série"
            if (p.isTimed && p.targetSec > 0) "$kind ${p.setNum} sur ${p.totalSets}. ${p.exName}, tenez ${durFr(p.targetSec)}."
            else "$kind ${p.setNum} sur ${p.totalSets}. ${p.exName}."
        }
        "switch_arm" -> "Changez de côté. Deuxième bras, sans repos."
        "superset_next" -> "Superset suivant : ${p.exName}, série ${p.setNum} sur ${p.totalSets}."
        "rest_start" -> "Série ${p.setNum} terminée. Repos ${durFr(p.restSec)}. Ensuite, série ${p.setNum + 1} sur ${p.totalSets}."
        "warn_10s" -> when {
            p.isTimed -> "Plus que 10 secondes. Tenez bon !"
            p.setNum > 0 && p.totalSets > 0 -> "Plus que 10 secondes. Préparez la série ${p.setNum} sur ${p.totalSets}."
            else -> "Plus que 10 secondes."
        }
        "set_timer_done" -> "Temps écoulé. Série terminée."
        "rest_done" -> "Fin du repos. Lancez la série ${p.setNum} sur ${p.totalSets}."
        "transition_done" -> "Transition terminée. Commencez ${p.exName}."
        "warmup_done" -> "Échauffement terminé."
        "cooldown_done" -> "Retour au calme terminé."
        "rest_minute" -> "Repos ${max(1, p.restSec / 60)} minutes."
        "pause" -> "Séance en pause."
        "resume" -> "Reprise de la séance."
        "workout_done" -> "Séance terminée. ${p.totalSets} séries effectuées. Volume total ${volFr(p.totalVolumeKg, useLb)}."
        else -> p.exName.ifEmpty { p.event }
    }

    private fun fmtNum(v: Double): String =
        if (abs(round(v) - v) < 0.05) "${round(v).toInt()}" else String.format(Locale.US, "%.1f", v)

    private fun dispWeight(kg: Double, useLb: Boolean): Double =
        if (useLb) round(kg * WeightUnitPref.KG_TO_LB * 2.0) / 2.0 else round(kg * 10.0) / 10.0

    private fun durEn(sec: Int): String {
        val m = sec / 60; val s = sec % 60
        return when {
            m > 0 && s > 0 -> "$m min $s sec"
            m > 0 -> "$m ${if (m == 1) "minute" else "minutes"}"
            else -> "$s seconds"
        }
    }

    private fun durRu(sec: Int): String {
        val m = sec / 60; val s = sec % 60
        return when {
            m > 0 && s > 0 -> "$m мин $s сек"
            m > 0 -> "$m мин"
            else -> "$s сек"
        }
    }

    private fun durPl(sec: Int): String {
        val m = sec / 60; val s = sec % 60
        return when {
            m > 0 && s > 0 -> "$m min $s sek"
            m > 0 -> "$m min"
            else -> "$s sekund"
        }
    }

    private fun weightEn(kg: Double, bw: Boolean, useLb: Boolean): String = when {
        bw -> "bodyweight"
        kg <= 0.0 -> ""
        else -> "${fmtNum(dispWeight(kg, useLb))} ${if (useLb) "pounds" else "kilograms"}"
    }

    private fun weightRu(kg: Double, bw: Boolean, useLb: Boolean): String = when {
        bw -> "собственный вес"
        kg <= 0.0 -> ""
        else -> "${fmtNum(dispWeight(kg, useLb))} ${if (useLb) "фунтов" else "килограммов"}"
    }

    private fun weightPl(kg: Double, bw: Boolean, useLb: Boolean): String = when {
        bw -> "ciężar własny"
        kg <= 0.0 -> ""
        else -> "${fmtNum(dispWeight(kg, useLb))} ${if (useLb) "funtów" else "kilogramów"}"
    }

    private fun volEn(kg: Double, useLb: Boolean): String =
        "${round(if (useLb) kg * WeightUnitPref.KG_TO_LB else kg).toInt()} ${if (useLb) "pounds" else "kilograms"}"

    private fun volRu(kg: Double, useLb: Boolean): String =
        "${round(if (useLb) kg * WeightUnitPref.KG_TO_LB else kg).toInt()} ${if (useLb) "фунтов" else "килограммов"}"

    private fun volPl(kg: Double, useLb: Boolean): String =
        "${round(if (useLb) kg * WeightUnitPref.KG_TO_LB else kg).toInt()} ${if (useLb) "funtów" else "kilogramów"}"

    private fun durDe(sec: Int): String {
        val m = sec / 60; val s = sec % 60
        return when {
            m > 0 && s > 0 -> "$m Min. $s Sek."
            m > 0 -> "$m ${if (m == 1) "Minute" else "Minuten"}"
            else -> "$s Sekunden"
        }
    }

    private fun durEs(sec: Int): String {
        val m = sec / 60; val s = sec % 60
        return when {
            m > 0 && s > 0 -> "$m min $s seg"
            m > 0 -> "$m ${if (m == 1) "minuto" else "minutos"}"
            else -> "$s segundos"
        }
    }

    private fun durFr(sec: Int): String {
        val m = sec / 60; val s = sec % 60
        return when {
            m > 0 && s > 0 -> "$m min $s sec"
            m > 0 -> "$m ${if (m == 1) "minute" else "minutes"}"
            else -> "$s secondes"
        }
    }

    private fun weightDe(kg: Double, bw: Boolean, useLb: Boolean): String = when {
        bw -> "Eigengewicht"
        kg <= 0.0 -> ""
        else -> "${fmtNum(dispWeight(kg, useLb))} ${if (useLb) "Pfund" else "Kilogramm"}"
    }

    private fun weightEs(kg: Double, bw: Boolean, useLb: Boolean): String = when {
        bw -> "peso corporal"
        kg <= 0.0 -> ""
        else -> "${fmtNum(dispWeight(kg, useLb))} ${if (useLb) "libras" else "kilos"}"
    }

    private fun weightFr(kg: Double, bw: Boolean, useLb: Boolean): String = when {
        bw -> "poids du corps"
        kg <= 0.0 -> ""
        else -> "${fmtNum(dispWeight(kg, useLb))} ${if (useLb) "livres" else "kilos"}"
    }

    private fun volDe(kg: Double, useLb: Boolean): String =
        "${round(if (useLb) kg * WeightUnitPref.KG_TO_LB else kg).toInt()} ${if (useLb) "Pfund" else "Kilogramm"}"

    private fun volEs(kg: Double, useLb: Boolean): String =
        "${round(if (useLb) kg * WeightUnitPref.KG_TO_LB else kg).toInt()} ${if (useLb) "libras" else "kilos"}"

    private fun volFr(kg: Double, useLb: Boolean): String =
        "${round(if (useLb) kg * WeightUnitPref.KG_TO_LB else kg).toInt()} ${if (useLb) "livres" else "kilos"}"
}
