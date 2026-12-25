import Foundation

/// Voice Coach 2.0: converts compact Protocol v2 `voice_event` payloads into natural
/// localized gym coaching phrases in EN, RU, and PL.
public enum VoicePhraseBuilder {

    public static func buildPhrase(
        for payload: VoiceEventPayload,
        language: AppLanguage,
        unitOverride: WeightUnitPref? = nil
    ) -> (text: String, bcp47: String) {
        // Legacy v1 passthrough
        if let legacy = payload.legacyText, !legacy.isEmpty {
            return (legacy, payload.legacyLang ?? language.bcp47)
        }

        let lang = language.resolvedCode
        let bcp47 = language.bcp47
        let useLb: Bool = {
            if let ov = unitOverride { return ov.isImperial }
            return payload.unit.lowercased() == "lb"
        }()

        let text: String
        switch lang {
        case "de":
            text = buildGerman(payload, useLb: useLb)
        case "es":
            text = buildSpanish(payload, useLb: useLb)
        case "fr":
            text = buildFrench(payload, useLb: useLb)
        case "ru":
            text = buildRussian(payload, useLb: useLb)
        case "pl":
            text = buildPolish(payload, useLb: useLb)
        default:
            text = buildEnglish(payload, useLb: useLb)
        }
        return (text, bcp47)
    }

    // MARK: - English

    private static func buildEnglish(_ p: VoiceEventPayload, useLb: Bool) -> String {
        switch p.event {
        case "workout_start":
            if p.targetSec > 0 {
                return "Starting \(p.exName). Warm-up \(max(1, p.targetSec / 60)) minutes."
            }
            if !p.nextEx.isEmpty {
                return "Starting \(p.exName). First exercise: \(p.nextEx)."
            }
            return "Starting \(p.exName.isEmpty ? "workout" : p.exName)."

        case "transition":
            if p.toCooldown {
                return "All exercises done. \(formatDurationEn(p.restSec)) transition to cool-down."
            }
            var msg = "Next exercise: \(p.exName), \(p.totalSets) sets"
            if p.isTimed && p.targetSec > 0 {
                msg += " of \(formatDurationEn(p.targetSec))"
            } else if p.reps > 0 {
                msg += " of \(p.reps) reps"
            }
            let w = formatWeightEn(p.weightKg, bw: p.bodyweight, useLb: useLb)
            if !w.isEmpty { msg += ", \(w)" }
            return msg + "."

        case "set_start":
            let kind = p.isWarmup ? "Warm-up set" : "Set"
            if p.isTimed && p.targetSec > 0 {
                return "\(kind) \(p.setNum) of \(p.totalSets). \(p.exName), hold \(formatDurationEn(p.targetSec))."
            }
            return "\(kind) \(p.setNum) of \(p.totalSets). \(p.exName)."

        case "switch_arm":
            return "Switch sides. Second arm, no rest."

        case "superset_next":
            return "Superset next: \(p.exName), set \(p.setNum) of \(p.totalSets)."

        case "rest_start":
            let nextSet = p.setNum + 1
            return "Set \(p.setNum) complete. Rest \(formatDurationEn(p.restSec)). Next: set \(nextSet) of \(p.totalSets)."

        case "warn_10s":
            if p.isTimed {
                return "10 seconds left. Hold strong."
            }
            if p.setNum > 0 && p.totalSets > 0 {
                return "10 seconds left. Get ready for set \(p.setNum) of \(p.totalSets)."
            }
            return "10 seconds remaining."

        case "set_timer_done":
            return "Time is up. Set complete."

        case "rest_done":
            return "Rest complete. Start set \(p.setNum) of \(p.totalSets)."

        case "transition_done":
            return "Transition complete. Begin \(p.exName)."

        case "warmup_done":
            return "Warm-up complete."

        case "cooldown_done":
            return "Cool-down complete."

        case "rest_minute":
            return "Rest \(max(1, p.restSec / 60)) minutes."

        case "pause":
            return "Workout paused."

        case "resume":
            return "Resuming workout."

        case "workout_done":
            let vol = formatVolumeEn(p.totalVolumeKg, useLb: useLb)
            return "Workout finished. \(p.totalSets) sets completed. Total volume \(vol)."

        default:
            return p.exName.isEmpty ? p.event : p.exName
        }
    }

    // MARK: - Russian

    private static func buildRussian(_ p: VoiceEventPayload, useLb: Bool) -> String {
        switch p.event {
        case "workout_start":
            if p.targetSec > 0 {
                return "Начинаем тренировку. \(p.exName). Разминка \(max(1, p.targetSec / 60)) минут."
            }
            if !p.nextEx.isEmpty {
                return "Начинаем тренировку. \(p.exName). Первое упражнение: \(p.nextEx)."
            }
            return "Начинаем тренировку."

        case "transition":
            if p.toCooldown {
                return "Все упражнения выполнены. Переход \(formatDurationRu(p.restSec)) к заминке."
            }
            var msg = "Переход \(formatDurationRu(p.restSec)). Следующее: \(p.exName), \(p.totalSets) по "
            msg += (p.isTimed && p.targetSec > 0) ? formatDurationRu(p.targetSec) : "\(p.reps)"
            let w = formatWeightRu(p.weightKg, bw: p.bodyweight, useLb: useLb)
            if !w.isEmpty { msg += ", \(w)" }
            return msg + "."

        case "set_start":
            let kind = p.isWarmup ? "Разминочный подход" : "Подход"
            if p.isTimed && p.targetSec > 0 {
                return "\(kind) \(p.setNum) из \(p.totalSets). \(p.exName), \(formatDurationRu(p.targetSec))."
            }
            return "\(kind) \(p.setNum) из \(p.totalSets). \(p.exName)."

        case "switch_arm":
            return "Смена руки. Вторая сторона без паузы."

        case "superset_next":
            return "Суперсет: \(p.exName), подход \(p.setNum) из \(p.totalSets)."

        case "rest_start":
            let nextSet = p.setNum + 1
            return "Подход \(p.setNum) завершён. Отдых \(formatDurationRu(p.restSec)). Далее подход \(nextSet) из \(p.totalSets)."

        case "warn_10s":
            if p.isTimed {
                return "Осталось 10 секунд. Держи!"
            }
            if p.setNum > 0 && p.totalSets > 0 {
                return "Осталось 10 секунд. Готовься к подходу \(p.setNum) из \(p.totalSets)."
            }
            return "Осталось 10 секунд."

        case "set_timer_done":
            return "Время вышло. Подход завершён."

        case "rest_done":
            return "Отдых окончен. Подход \(p.setNum) из \(p.totalSets)."

        case "transition_done":
            return "Переход окончен. Начинаем \(p.exName)."

        case "warmup_done":
            return "Разминка окончена."

        case "cooldown_done":
            return "Заминка окончена."

        case "rest_minute":
            return "Отдых \(max(1, p.restSec / 60)) минут."

        case "pause":
            return "Пауза."

        case "resume":
            return "Продолжаем тренировку."

        case "workout_done":
            let vol = formatVolumeRu(p.totalVolumeKg, useLb: useLb)
            return "Тренировка завершена. Выполнено подходов: \(p.totalSets). Тоннаж \(vol)."

        default:
            return p.exName.isEmpty ? p.event : p.exName
        }
    }

    // MARK: - Polish

    private static func buildPolish(_ p: VoiceEventPayload, useLb: Bool) -> String {
        switch p.event {
        case "workout_start":
            if p.targetSec > 0 {
                return "Zaczynamy \(p.exName). Rozgrzewka \(max(1, p.targetSec / 60)) minut."
            }
            if !p.nextEx.isEmpty {
                return "Zaczynamy \(p.exName). Pierwsze ćwiczenie: \(p.nextEx)."
            }
            return "Zaczynamy trening."

        case "transition":
            if p.toCooldown {
                return "Wszystkie ćwiczenia ukończone. Przejście \(formatDurationPl(p.restSec)) do schłodzenia."
            }
            var msg = "Następne ćwiczenie: \(p.exName), \(p.totalSets) serie po "
            msg += (p.isTimed && p.targetSec > 0) ? formatDurationPl(p.targetSec) : "\(p.reps)"
            let w = formatWeightPl(p.weightKg, bw: p.bodyweight, useLb: useLb)
            if !w.isEmpty { msg += ", \(w)" }
            return msg + "."

        case "set_start":
            let kind = p.isWarmup ? "Seria rozgrzewkowa" : "Seria"
            if p.isTimed && p.targetSec > 0 {
                return "\(kind) \(p.setNum) z \(p.totalSets). \(p.exName), \(formatDurationPl(p.targetSec))."
            }
            return "\(kind) \(p.setNum) z \(p.totalSets). \(p.exName)."

        case "switch_arm":
            return "Zmiana ręki. Druga strona bez przerwy."

        case "superset_next":
            return "Superseria: \(p.exName), seria \(p.setNum) z \(p.totalSets)."

        case "rest_start":
            let nextSet = p.setNum + 1
            return "Seria \(p.setNum) zakończona. Przerwa \(formatDurationPl(p.restSec)). Kolejna seria \(nextSet) z \(p.totalSets)."

        case "warn_10s":
            if p.isTimed {
                return "Zostało 10 sekund. Trzymaj!"
            }
            if p.setNum > 0 && p.totalSets > 0 {
                return "Zostało 10 sekund. Przygotuj się do serii \(p.setNum) z \(p.totalSets)."
            }
            return "Zostało 10 sekund."

        case "set_timer_done":
            return "Czas minął. Seria zakończona."

        case "rest_done":
            return "Koniec przerwy. Seria \(p.setNum) z \(p.totalSets)."

        case "transition_done":
            return "Koniec przejścia. Zaczynamy \(p.exName)."

        case "warmup_done":
            return "Rozgrzewka zakończona."

        case "cooldown_done":
            return "Schłodzenie zakończone."

        case "rest_minute":
            return "Przerwa \(max(1, p.restSec / 60)) minut."

        case "pause":
            return "Pauza."

        case "resume":
            return "Wznawiamy trening."

        case "workout_done":
            let vol = formatVolumePl(p.totalVolumeKg, useLb: useLb)
            return "Trening zakończony. Wykonano \(p.totalSets) serii. Objętość \(vol)."

        default:
            return p.exName.isEmpty ? p.event : p.exName
        }
    }

    // MARK: - German

    private static func buildGerman(_ p: VoiceEventPayload, useLb: Bool) -> String {
        let unitW = useLb ? "Pfund" : "Kilogramm"
        let dur: (Int) -> String = { sec in
            let m = sec / 60; let s = sec % 60
            if m > 0 && s > 0 { return "\(m) Min \(s) Sek" }
            if m > 0 { return "\(m) Minuten" }
            return "\(s) Sekunden"
        }
        switch p.event {
        case "workout_start":
            if p.targetSec > 0 { return "Training startet: \(p.exName). Aufwärmen \(max(1, p.targetSec / 60)) Minuten." }
            if !p.nextEx.isEmpty { return "Training startet: \(p.exName). Erste Übung: \(p.nextEx)." }
            return "Training startet."
        case "transition":
            if p.toCooldown { return "Alle Übungen fertig. \(dur(p.restSec)) Übergang zum Cool-down." }
            let goal = (p.isTimed && p.targetSec > 0) ? dur(p.targetSec) : "\(p.reps) Wiederholungen"
            let w = p.bodyweight ? "Eigengewicht" : (p.weightKg > 0 ? "\(formatNum(displayWeight(p.weightKg, useLb: useLb))) \(unitW)" : "")
            return "Nächste Übung: \(p.exName), \(p.totalSets) Sätze à \(goal)\(w.isEmpty ? "" : ", \(w)")."
        case "set_start":
            let kind = p.isWarmup ? "Aufwärmsatz" : "Satz"
            if p.isTimed && p.targetSec > 0 { return "\(kind) \(p.setNum) von \(p.totalSets). \(p.exName), \(dur(p.targetSec)) halten." }
            return "\(kind) \(p.setNum) von \(p.totalSets). \(p.exName)."
        case "switch_arm": return "Seitenwechsel. Zweiter Arm ohne Pause."
        case "superset_next": return "Supersatz: \(p.exName), Satz \(p.setNum) von \(p.totalSets)."
        case "rest_start": return "Satz \(p.setNum) fertig. Pause \(dur(p.restSec)). Nächster Satz \(p.setNum + 1) von \(p.totalSets)."
        case "warn_10s": return p.isTimed ? "Noch 10 Sekunden. Halten!" : "Noch 10 Sekunden bis Satz \(p.setNum)."
        case "set_timer_done": return "Zeit abgelaufen. Satz beendet."
        case "rest_done": return "Pause vorbei. Starte Satz \(p.setNum) von \(p.totalSets)."
        case "transition_done": return "Übergang vorbei. Starte \(p.exName)."
        case "warmup_done": return "Aufwärmen beendet."
        case "cooldown_done": return "Cool-down beendet."
        case "rest_minute": return "Pause \(max(1, p.restSec / 60)) Minuten."
        case "pause": return "Training pausiert."
        case "resume": return "Training wird fortgesetzt."
        case "workout_done":
            let v = Int((useLb ? p.totalVolumeKg * WeightUnitPref.kgToLb : p.totalVolumeKg).rounded())
            return "Training abgeschlossen. \(p.totalSets) Sätze, Gesamtvolumen \(v) \(unitW)."
        default: return p.exName.isEmpty ? p.event : p.exName
        }
    }

    // MARK: - Spanish

    private static func buildSpanish(_ p: VoiceEventPayload, useLb: Bool) -> String {
        let unitW = useLb ? "libras" : "kilogramos"
        let dur: (Int) -> String = { sec in
            let m = sec / 60; let s = sec % 60
            if m > 0 && s > 0 { return "\(m) min \(s) seg" }
            if m > 0 { return "\(m) minutos" }
            return "\(s) segundos"
        }
        switch p.event {
        case "workout_start":
            if p.targetSec > 0 { return "Empezando \(p.exName). Calentamiento \(max(1, p.targetSec / 60)) minutos." }
            if !p.nextEx.isEmpty { return "Empezando \(p.exName). Primer ejercicio: \(p.nextEx)." }
            return "Empezando entrenamiento."
        case "transition":
            if p.toCooldown { return "Ejercicios completados. Transición \(dur(p.restSec)) al enfriamiento." }
            let goal = (p.isTimed && p.targetSec > 0) ? dur(p.targetSec) : "\(p.reps) repeticiones"
            let w = p.bodyweight ? "peso corporal" : (p.weightKg > 0 ? "\(formatNum(displayWeight(p.weightKg, useLb: useLb))) \(unitW)" : "")
            return "Siguiente ejercicio: \(p.exName), \(p.totalSets) series de \(goal)\(w.isEmpty ? "" : ", \(w)")."
        case "set_start":
            let kind = p.isWarmup ? "Serie de calentamiento" : "Serie"
            if p.isTimed && p.targetSec > 0 { return "\(kind) \(p.setNum) de \(p.totalSets). \(p.exName), mantén \(dur(p.targetSec))." }
            return "\(kind) \(p.setNum) de \(p.totalSets). \(p.exName)."
        case "switch_arm": return "Cambia de lado. Segundo brazo sin descanso."
        case "superset_next": return "Superserie: \(p.exName), serie \(p.setNum) de \(p.totalSets)."
        case "rest_start": return "Serie \(p.setNum) completada. Descansa \(dur(p.restSec)). Siguiente serie \(p.setNum + 1) de \(p.totalSets)."
        case "warn_10s": return p.isTimed ? "Quedan 10 segundos. ¡Aguanta!" : "Quedan 10 segundos para la serie \(p.setNum)."
        case "set_timer_done": return "Tiempo terminado. Serie completada."
        case "rest_done": return "Fin del descanso. Empieza serie \(p.setNum) de \(p.totalSets)."
        case "transition_done": return "Transición terminada. Empieza \(p.exName)."
        case "warmup_done": return "Calentamiento terminado."
        case "cooldown_done": return "Enfriamiento terminado."
        case "rest_minute": return "Descanso \(max(1, p.restSec / 60)) minutos."
        case "pause": return "Entrenamiento en pausa."
        case "resume": return "Reanudando entrenamiento."
        case "workout_done":
            let v = Int((useLb ? p.totalVolumeKg * WeightUnitPref.kgToLb : p.totalVolumeKg).rounded())
            return "Entrenamiento finalizado. \(p.totalSets) series, volumen total \(v) \(unitW)."
        default: return p.exName.isEmpty ? p.event : p.exName
        }
    }

    // MARK: - French

    private static func buildFrench(_ p: VoiceEventPayload, useLb: Bool) -> String {
        let unitW = useLb ? "livres" : "kilogrammes"
        let dur: (Int) -> String = { sec in
            let m = sec / 60; let s = sec % 60
            if m > 0 && s > 0 { return "\(m) min \(s) sec" }
            if m > 0 { return "\(m) minutes" }
            return "\(s) secondes"
        }
        switch p.event {
        case "workout_start":
            if p.targetSec > 0 { return "Début de \(p.exName). Échauffement \(max(1, p.targetSec / 60)) minutes." }
            if !p.nextEx.isEmpty { return "Début de \(p.exName). Premier exercice: \(p.nextEx)." }
            return "Début de la séance."
        case "transition":
            if p.toCooldown { return "Exercices terminés. Transition \(dur(p.restSec)) vers le retour au calme." }
            let goal = (p.isTimed && p.targetSec > 0) ? dur(p.targetSec) : "\(p.reps) répétitions"
            let w = p.bodyweight ? "poids de corps" : (p.weightKg > 0 ? "\(formatNum(displayWeight(p.weightKg, useLb: useLb))) \(unitW)" : "")
            return "Prochain exercice: \(p.exName), \(p.totalSets) séries de \(goal)\(w.isEmpty ? "" : ", \(w)")."
        case "set_start":
            let kind = p.isWarmup ? "Série d'échauffement" : "Série"
            if p.isTimed && p.targetSec > 0 { return "\(kind) \(p.setNum) sur \(p.totalSets). \(p.exName), tenez \(dur(p.targetSec))." }
            return "\(kind) \(p.setNum) sur \(p.totalSets). \(p.exName)."
        case "switch_arm": return "Changez de côté. Deuxième bras sans repos."
        case "superset_next": return "Superset: \(p.exName), série \(p.setNum) sur \(p.totalSets)."
        case "rest_start": return "Série \(p.setNum) terminée. Repos \(dur(p.restSec)). Prochaine série \(p.setNum + 1) sur \(p.totalSets)."
        case "warn_10s": return p.isTimed ? "10 secondes restantes. Tenez bon !" : "10 secondes avant la série \(p.setNum)."
        case "set_timer_done": return "Temps écoulé. Série terminée."
        case "rest_done": return "Fin du repos. Lancez la série \(p.setNum) sur \(p.totalSets)."
        case "transition_done": return "Transition terminée. Commencez \(p.exName)."
        case "warmup_done": return "Échauffement terminé."
        case "cooldown_done": return "Retour au calme terminé."
        case "rest_minute": return "Repos \(max(1, p.restSec / 60)) minutes."
        case "pause": return "Séance en pause."
        case "resume": return "Reprise de la séance."
        case "workout_done":
            let v = Int((useLb ? p.totalVolumeKg * WeightUnitPref.kgToLb : p.totalVolumeKg).rounded())
            return "Séance terminée. \(p.totalSets) séries, volume total \(v) \(unitW)."
        default: return p.exName.isEmpty ? p.event : p.exName
        }
    }

    // MARK: - Formatting Helpers

    private static func formatNum(_ val: Double) -> String {
        if abs(val.rounded() - val) < 0.05 { return "\(Int(val.rounded()))" }
        return String(format: "%.1f", val)
    }

    private static func displayWeight(_ kg: Double, useLb: Bool) -> Double {
        useLb ? ((kg * WeightUnitPref.kgToLb * 2.0).rounded() / 2.0) : ((kg * 10.0).rounded() / 10.0)
    }

    private static func formatDurationEn(_ sec: Int) -> String {
        let m = sec / 60; let s = sec % 60
        if m > 0 && s > 0 { return "\(m) min \(s) sec" }
        if m > 0 { return "\(m) \(m == 1 ? "minute" : "minutes")" }
        return "\(s) seconds"
    }

    private static func formatDurationRu(_ sec: Int) -> String {
        let m = sec / 60; let s = sec % 60
        if m > 0 && s > 0 { return "\(m) мин \(s) сек" }
        if m > 0 { return "\(m) мин" }
        return "\(s) сек"
    }

    private static func formatDurationPl(_ sec: Int) -> String {
        let m = sec / 60; let s = sec % 60
        if m > 0 && s > 0 { return "\(m) min \(s) sek" }
        if m > 0 { return "\(m) min" }
        return "\(s) sekund"
    }

    private static func formatWeightEn(_ kg: Double, bw: Bool, useLb: Bool) -> String {
        if bw { return "bodyweight" }
        guard kg > 0 else { return "" }
        return "\(formatNum(displayWeight(kg, useLb: useLb))) \(useLb ? "pounds" : "kilograms")"
    }

    private static func formatWeightRu(_ kg: Double, bw: Bool, useLb: Bool) -> String {
        if bw { return "собственный вес" }
        guard kg > 0 else { return "" }
        return "\(formatNum(displayWeight(kg, useLb: useLb))) \(useLb ? "фунтов" : "килограммов")"
    }

    private static func formatWeightPl(_ kg: Double, bw: Bool, useLb: Bool) -> String {
        if bw { return "ciężar własny" }
        guard kg > 0 else { return "" }
        return "\(formatNum(displayWeight(kg, useLb: useLb))) \(useLb ? "funtów" : "kilogramów")"
    }

    private static func formatVolumeEn(_ kg: Double, useLb: Bool) -> String {
        let v = Int((useLb ? kg * WeightUnitPref.kgToLb : kg).rounded())
        return "\(v) \(useLb ? "pounds" : "kilograms")"
    }

    private static func formatVolumeRu(_ kg: Double, useLb: Bool) -> String {
        let v = Int((useLb ? kg * WeightUnitPref.kgToLb : kg).rounded())
        return "\(v) \(useLb ? "фунтов" : "килограммов")"
    }

    private static func formatVolumePl(_ kg: Double, useLb: Bool) -> String {
        let v = Int((useLb ? kg * WeightUnitPref.kgToLb : kg).rounded())
        return "\(v) \(useLb ? "funtów" : "kilogramów")"
    }
}
