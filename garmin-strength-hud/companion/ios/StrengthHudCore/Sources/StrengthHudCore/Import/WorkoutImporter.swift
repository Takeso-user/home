import Foundation

/// Imports workout plans from:
/// 1) Free-form text (Telegram / Notes / Strong / Hevy / ChatGPT)
/// 2) Garmin binary `.fit` Workout files (Global Messages 26 & 27)
/// 3) Shared Strength HUD JSON (v2 or legacy v1)
public enum WorkoutImporter {

    public enum ImportError: Error, LocalizedError, Equatable {
        case emptyInput
        case noExercisesFound
        case invalidFitFile
        case invalidJson

        public var errorDescription: String? {
            switch self {
            case .emptyInput: return "Input is empty"
            case .noExercisesFound: return "No exercises detected"
            case .invalidFitFile: return "Invalid or unsupported Garmin .fit workout file"
            case .invalidJson: return "Invalid Strength HUD JSON format"
            }
        }
    }

    // MARK: - 1. Smart Text Importer

    public static func parseText(
        _ rawText: String,
        defaultTitle: String = "Imported Workout",
        defaultRestSec: Int = 90
    ) throws -> WorkoutPlan {
        let lines = rawText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !lines.isEmpty else { throw ImportError.emptyInput }

        var title = defaultTitle
        var warmupSec = 0
        var cooldownSec = 0
        var exercises: [PlannedExercise] = []

        for (index, line) in lines.enumerated() {
            let lower = line.lowercased()

            // Detect title on first line if it has no sets/reps pattern
            if index == 0,
               !line.contains("x"), !line.contains("х"), !line.contains("×"),
               line.count <= 40,
               !lower.contains("warmup"), !lower.contains("размин"), !lower.contains("rozgrz") {
                title = line.trimmingCharacters(in: CharacterSet(charactersIn: "#:* -"))
                continue
            }

            // Detect warmup / cooldown header lines (e.g. "Warmup 10m", "Разминка 5 мин")
            if lower.contains("warmup") || lower.contains("warm-up") || lower.contains("размин") || lower.contains("rozgrz") {
                if let mins = firstInt(matching: #"(\d+)\s*(m|min|мин)"#, in: lower) {
                    warmupSec = mins * 60
                    continue
                }
            }
            if lower.contains("cooldown") || lower.contains("cool-down") || lower.contains("замин") || lower.contains("schłod") {
                if let mins = firstInt(matching: #"(\d+)\s*(m|min|мин)"#, in: lower) {
                    cooldownSec = mins * 60
                    continue
                }
            }

            if let parsed = parseExerciseLine(line, defaultRestSec: defaultRestSec) {
                exercises.append(parsed)
            }
        }

        guard !exercises.isEmpty else { throw ImportError.noExercisesFound }

        return WorkoutPlan(
            title: title.isEmpty ? defaultTitle : title,
            warmupSec: warmupSec,
            cooldownSec: cooldownSec,
            transitionRestSec: 90,
            exercises: exercises
        )
    }

    private static func parseExerciseLine(_ rawLine: String, defaultRestSec: Int) -> PlannedExercise? {
        var line = rawLine.trimmingCharacters(in: CharacterSet(charactersIn: "•-* "))
        var supersetId = ""

        // Detect superset prefix like "A1." or "A2)" or "[SS A]"
        if let ssMatch = firstCapture(matching: #"^([A-Za-z])\d+[\.\)\:]\s*"#, in: line) {
            supersetId = ssMatch.uppercased()
            line = replacingRegex(#"^[A-Za-z]\d+[\.\)\:]\s*"#, in: line, with: "")
        } else if let ssTag = firstCapture(matching: #"(?i)\bSS\s*([A-Z])\b"#, in: line) {
            supersetId = ssTag.uppercased()
            line = replacingRegex(#"(?i)\bSS\s*[A-Z]\b"#, in: line, with: "")
        } else {
            // Strip standard numbering "1. " or "2) "
            line = replacingRegex(#"^\d+[\.\)]\s*"#, in: line, with: "")
        }

        // Match Sets x Reps OR Sets x Seconds (supports Latin x, Cyrillic х, multiplication ×)
        let setsRepsPattern = #"(\d{1,2})\s*[xх×XХ]\s*(\d{1,3})\s*(s|sec|сек)?"#
        guard let regex = try? NSRegularExpression(pattern: setsRepsPattern, options: []) else { return nil }
        let ns = line as NSString
        guard let match = regex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else {
            return nil
        }

        let sets = Int(ns.substring(with: match.range(at: 1))) ?? 3
        let countVal = Int(ns.substring(with: match.range(at: 2))) ?? 10
        let isTimed = (match.range(at: 3).location != NSNotFound)

        // Extract name (text before the sets x reps token)
        var namePart = ns.substring(to: match.range.location)
            .trimmingCharacters(in: CharacterSet(charactersIn: " :-–—|,("))
        if namePart.isEmpty {
            namePart = "Exercise"
        }

        // Parse weight (kg or lb)
        let lower = line.lowercased()
        var weightKg = 0.0
        var isBodyweight = lower.contains("bw") || lower.contains("bodyweight") || lower.contains("собств") || lower.contains("własny")

        if !isBodyweight {
            if let kgStr = firstCapture(matching: #"(\d+(?:[\.,]\d+)?)\s*(kg|кг)"#, in: lower) {
                weightKg = Double(kgStr.replacingOccurrences(of: ",", with: ".")) ?? 0
            } else if let lbStr = firstCapture(matching: #"(\d+(?:[\.,]\d+)?)\s*(lb|lbs)"#, in: lower) {
                let lb = Double(lbStr.replacingOccurrences(of: ",", with: ".")) ?? 0
                weightKg = lb / WeightUnitPref.kgToLb
            }
        }

        // Parse optional rest (e.g. "rest 120s" / "отдых 90с" / "rest 2m")
        var restSec = defaultRestSec
        if let rSec = firstInt(matching: #"(?:rest|отд(?:ых)?|przerwa)\s*[:=]?\s*(\d+)\s*(?:s|sec|сек|с)?"#, in: lower) {
            restSec = (rSec <= 10) ? (rSec * 60) : rSec
        }

        let isUnilateral = lower.contains("1-arm") || lower.contains("1 arm") || lower.contains("2 arms")
            || lower.contains("одной рук") || lower.contains("1 р.") || lower.contains("1 ręk")

        // Try matching against BuiltInCatalog for canonical ID and muscle group
        let matchedCat = matchCatalogExercise(name: namePart)
        let exId = matchedCat?.id ?? slugify(namePart)
        let group = matchedCat?.group.rawValue ?? "Gym"

        if weightKg == 0 && !isBodyweight, let cat = matchedCat {
            isBodyweight = cat.bodyweight
            weightKg = cat.defaultWeightKg
        }

        return PlannedExercise(
            exerciseId: exId,
            name: String(namePart.prefix(28)),
            group: group,
            sets: sets,
            warmupSets: 0,
            reps: isTimed ? 1 : countVal,
            weightKg: isBodyweight ? 0 : weightKg,
            restSec: restSec,
            unilateral: isUnilateral || (matchedCat?.unilateral ?? false),
            bodyweight: isBodyweight,
            timed: isTimed || (matchedCat?.timed ?? false),
            targetSec: isTimed ? countVal : (matchedCat?.targetSec ?? 0),
            supersetId: supersetId
        )
    }

    // MARK: - 2. Garmin Binary .FIT Workout File Parser (Global Msg 26 & 27)

    private struct FitFieldDef {
        let num: UInt8
        let size: Int
        let baseType: UInt8
    }

    private struct FitLocalDef {
        let globalMsgNum: UInt16
        let bigEndian: Bool
        let fields: [FitFieldDef]
    }

    private struct RawFitStep {
        var name: String = ""
        var notes: String = ""
        var durationType: UInt8 = 0
        var durationValue: UInt32 = 0
        var intensity: UInt8 = 0 // 0=active, 1=rest, 2=warmup, 3=cooldown
        var targetType: UInt8 = 0
        var exerciseCategory: UInt16 = 0xFFFF
    }

    /// Parses a standard Garmin `.fit` Workout file (`file_type == 5`) into a `WorkoutPlan`.
    public static func parseFitWorkout(_ data: Data) throws -> WorkoutPlan {
        let bytes = [UInt8](data)
        guard bytes.count >= 14 else { throw ImportError.invalidFitFile }

        let headerSize = Int(bytes[0])
        guard headerSize >= 12, bytes.count > headerSize else { throw ImportError.invalidFitFile }
        // Verify ".FIT" ASCII signature at bytes[8..11]
        guard bytes[8] == 0x2E, bytes[9] == 0x46, bytes[10] == 0x49, bytes[11] == 0x54 else {
            throw ImportError.invalidFitFile
        }

        let dataSize = Int(UInt32(bytes[4]) | (UInt32(bytes[5]) << 8) | (UInt32(bytes[6]) << 16) | (UInt32(bytes[7]) << 24))
        let dataEnd = min(bytes.count, headerSize + dataSize)

        var pos = headerSize
        var localDefs: [UInt8: FitLocalDef] = [:]
        var workoutTitle = "Garmin FIT Workout"
        var steps: [RawFitStep] = []

        while pos < dataEnd {
            let recordHeader = bytes[pos]
            pos += 1

            // Compressed timestamp header (bit 7 == 1) -> skip safely
            if (recordHeader & 0x80) != 0 {
                break
            }

            let isDefinition = (recordHeader & 0x40) != 0
            let hasDevFields = (recordHeader & 0x20) != 0
            let localMsgType = recordHeader & 0x0F

            if isDefinition {
                guard pos + 5 <= dataEnd else { break }
                let arch = bytes[pos + 1]
                let bigEndian = (arch == 1)
                let globalNum: UInt16 = bigEndian
                    ? (UInt16(bytes[pos + 2]) << 8) | UInt16(bytes[pos + 3])
                    : UInt16(bytes[pos + 2]) | (UInt16(bytes[pos + 3]) << 8)
                let numFields = Int(bytes[pos + 4])
                pos += 5

                var fields: [FitFieldDef] = []
                for _ in 0..<numFields {
                    guard pos + 3 <= dataEnd else { break }
                    fields.append(FitFieldDef(num: bytes[pos], size: Int(bytes[pos + 1]), baseType: bytes[pos + 2]))
                    pos += 3
                }
                if hasDevFields && pos < dataEnd {
                    let devCount = Int(bytes[pos])
                    pos += 1 + devCount * 3
                }
                localDefs[localMsgType] = FitLocalDef(globalMsgNum: globalNum, bigEndian: bigEndian, fields: fields)
            } else {
                guard let def = localDefs[localMsgType] else { break }
                var step = RawFitStep()
                var wktName: String?

                for f in def.fields {
                    guard pos + f.size <= dataEnd else { pos = dataEnd; break }
                    let slice = Array(bytes[pos..<(pos + f.size)])
                    pos += f.size

                    if def.globalMsgNum == 26 { // workout message
                        if f.num == 8 { // wkt_name
                            wktName = decodeFitString(slice)
                        }
                    } else if def.globalMsgNum == 27 { // workout_step message
                        switch f.num {
                        case 0: step.name = decodeFitString(slice) ?? ""
                        case 1: step.durationType = slice.first ?? 0
                        case 2: step.durationValue = decodeUInt32(slice, bigEndian: def.bigEndian)
                        case 3: step.targetType = slice.first ?? 0
                        case 7: step.intensity = slice.first ?? 0
                        case 8: step.notes = decodeFitString(slice) ?? ""
                        case 10: step.exerciseCategory = decodeUInt16(slice, bigEndian: def.bigEndian)
                        default: break
                        }
                    }
                }

                if def.globalMsgNum == 26, let n = wktName, !n.isEmpty {
                    workoutTitle = n
                } else if def.globalMsgNum == 27 {
                    steps.append(step)
                }
            }
        }

        // Collapse FIT workout_steps (including repeat blocks: durationType == 6) into PlannedExercises
        var warmupSec = 0
        var cooldownSec = 0
        var exercises: [PlannedExercise] = []
        var i = 0

        while i < steps.count {
            let s = steps[i]
            // Intensity 2 = Warmup, Intensity 3 = Cooldown
            if s.intensity == 2 && s.durationType == 0 { // time in ms
                warmupSec += Int(s.durationValue / 1000)
                i += 1
                continue
            }
            if s.intensity == 3 && s.durationType == 0 {
                cooldownSec += Int(s.durationValue / 1000)
                i += 1
                continue
            }
            // Repeat step (durationType == 6: durationValue = startStepIndex, targetValue/sets ~ 3)
            if s.durationType == 6 {
                // Apply repeat count if previous exercise exists (simple heuristic)
                if !exercises.isEmpty && s.durationValue < UInt32(steps.count) {
                    let repeatSets = max(2, min(10, Int(s.targetType > 1 ? s.targetType : 3)))
                    exercises[exercises.count - 1].sets = repeatSets
                }
                i += 1
                continue
            }
            // Rest step (intensity == 1) updates previous exercise restSec
            if s.intensity == 1 {
                if !exercises.isEmpty && s.durationType == 0 && s.durationValue > 0 {
                    exercises[exercises.count - 1].restSec = max(15, Int(s.durationValue / 1000))
                }
                i += 1
                continue
            }

            // Active exercise step
            let rawName = !s.name.isEmpty ? s.name : (!s.notes.isEmpty ? s.notes : fitCategoryName(s.exerciseCategory))
            let isReps = (s.durationType == 29)
            let isTimed = (s.durationType == 0 && s.durationValue > 0)
            let reps = isReps ? max(1, Int(s.durationValue)) : 12
            let targetSec = isTimed ? max(10, Int(s.durationValue / 1000)) : 0
            let cat = matchCatalogExercise(name: rawName)

            exercises.append(PlannedExercise(
                exerciseId: cat?.id ?? slugify(rawName),
                name: String(rawName.prefix(28)),
                group: cat?.group.rawValue ?? "Gym",
                sets: 3,
                warmupSets: 0,
                reps: isTimed ? 1 : reps,
                weightKg: cat?.defaultWeightKg ?? 0,
                restSec: 90,
                unilateral: cat?.unilateral ?? false,
                bodyweight: cat?.bodyweight ?? false,
                timed: isTimed,
                targetSec: targetSec,
                supersetId: ""
            ))
            i += 1
        }

        guard !exercises.isEmpty else { throw ImportError.noExercisesFound }

        return WorkoutPlan(
            title: workoutTitle,
            warmupSec: warmupSec,
            cooldownSec: cooldownSec,
            transitionRestSec: 90,
            exercises: exercises
        )
    }

    // MARK: - 3. Shared JSON Bundle Importer (v2, legacy v1, single plan, or JSON array)

    /// Converts common cloud share links (Google Drive, Dropbox, GitHub) into direct raw download URLs.
    public static func resolveCloudDownloadURL(_ rawUrl: String) -> String {
        let trimmed = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        // Google Drive: https://drive.google.com/file/d/<ID>/view?... -> direct download
        if let id = firstCapture(matching: #"drive\.google\.com/file/d/([A-Za-z0-9_-]+)"#, in: trimmed) {
            return "https://drive.google.com/uc?export=download&id=\(id)"
        }
        if let id = firstCapture(matching: #"drive\.google\.com/(?:open|uc)\?(?:[^#]*&)?id=([A-Za-z0-9_-]+)"#, in: trimmed) {
            return "https://drive.google.com/uc?export=download&id=\(id)"
        }
        // Dropbox share link: dl=0 -> dl=1
        if trimmed.contains("dropbox.com/") {
            if trimmed.contains("dl=0") {
                return trimmed.replacingOccurrences(of: "dl=0", with: "dl=1")
            } else if !trimmed.contains("dl=1") {
                return trimmed + (trimmed.contains("?") ? "&dl=1" : "?dl=1")
            }
        }
        // GitHub blob -> raw
        if trimmed.contains("github.com/") && trimmed.contains("/blob/") {
            return trimmed
                .replacingOccurrences(of: "https://github.com/", with: "https://raw.githubusercontent.com/")
                .replacingOccurrences(of: "/blob/", with: "/")
        }
        return trimmed
    }

    /// Auto-detects binary Garmin .FIT, Strength HUD JSON, or plain workout text from raw bytes.
    public static func parseAutoData(_ data: Data, filenameHint: String? = nil) throws -> [WorkoutPlan] {
        let bytes = [UInt8](data)
        let isFitMagic = bytes.count >= 12
            && bytes[8] == 0x2E && bytes[9] == 0x46 && bytes[10] == 0x49 && bytes[11] == 0x54
        if isFitMagic || filenameHint?.lowercased().hasSuffix(".fit") == true {
            return [try parseFitWorkout(data)]
        }
        if let text = String(data: data, encoding: .utf8) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("{") || trimmed.hasPrefix("[") {
                return try parseJsonBundle(data)
            }
            return [try parseText(trimmed)]
        }
        return try parseJsonBundle(data)
    }

    public static func parseJsonBundle(_ data: Data) throws -> [WorkoutPlan] {
        guard let parsed = try? JSONSerialization.jsonObject(with: data) else {
            throw ImportError.invalidJson
        }

        // Support top-level array of workout plan objects
        if let arr = parsed as? [[String: Any]] {
            var list: [WorkoutPlan] = []
            for item in arr {
                if let plan = parsePlanDict(item, catById: [:], defaultRest: 90) {
                    list.append(plan)
                }
            }
            guard !list.isEmpty else { throw ImportError.noExercisesFound }
            return list
        }

        guard let root = parsed as? [String: Any] else {
            throw ImportError.invalidJson
        }
        var catById: [String: [String: Any]] = [:]
        if let rawCat = root["catalog"] as? [[String: Any]] {
            for item in rawCat {
                if let id = item["id"] as? String {
                    catById[id] = item
                }
            }
        }

        var plans: [WorkoutPlan] = []
        let defaultRest = (root["defaultRestSec"] as? NSNumber)?.intValue ?? 90

        if let rawWorkouts = root["workouts"] as? [[String: Any]] {
            for w in rawWorkouts {
                if let plan = parsePlanDict(w, catById: catById, defaultRest: defaultRest) {
                    plans.append(plan)
                }
            }
        } else if let rawDays = root["days"] as? [String: [String: Any]] {
            for key in rawDays.keys.sorted() {
                if var day = rawDays[key] {
                    day["id"] = day["id"] ?? key
                    if let plan = parsePlanDict(day, catById: catById, defaultRest: defaultRest) {
                        plans.append(plan)
                    }
                }
            }
        } else if root["exercises"] is [[String: Any]] {
            // Single workout JSON object
            if let plan = parsePlanDict(root, catById: catById, defaultRest: defaultRest) {
                plans.append(plan)
            }
        }

        guard !plans.isEmpty else { throw ImportError.noExercisesFound }
        return plans
    }

    private static func parsePlanDict(
        _ dict: [String: Any],
        catById: [String: [String: Any]],
        defaultRest: Int
    ) -> WorkoutPlan? {
        guard let rawEx = dict["exercises"] as? [[String: Any]], !rawEx.isEmpty else { return nil }
        let id = dict["id"] as? String ?? "imp_\(Int.random(in: 1000...9999))"
        let title = dict["title"] as? String ?? id
        let warmup = (dict["warmupSec"] as? NSNumber)?.intValue ?? 0
        let cooldown = (dict["cooldownSec"] as? NSNumber)?.intValue ?? 0
        let trans = (dict["transitionRestSec"] as? NSNumber)?.intValue ?? 90

        var list: [PlannedExercise] = []
        for ex in rawEx {
            let exId = ex["id"] as? String ?? "ex"
            let cat = catById[exId]
            let name = ex["name"] as? String ?? cat?["name"] as? String ?? exId
            let group = ex["group"] as? String ?? cat?["group"] as? String ?? "Gym"
            let sets = (ex["sets"] as? NSNumber)?.intValue ?? 3
            let wu = (ex["warmupSets"] as? NSNumber)?.intValue ?? 0
            let reps = ((ex["reps"] ?? ex["targetReps"]) as? NSNumber)?.intValue ?? 12
            let weight = ((ex["weight"] ?? cat?["weight"]) as? NSNumber)?.doubleValue ?? 0
            let rest = (ex["restSec"] as? NSNumber)?.intValue ?? defaultRest
            let uni = ((ex["uni"] ?? ex["unilateral"] ?? cat?["uni"]) as? NSNumber)?.boolValue ?? false
            let bw = ((ex["bw"] ?? ex["bodyweight"] ?? cat?["bw"]) as? NSNumber)?.boolValue ?? false
            let timed = ((ex["timed"] ?? cat?["timed"]) as? NSNumber)?.boolValue ?? false
            let targetSec = ((ex["targetSec"] ?? cat?["targetSec"]) as? NSNumber)?.intValue ?? 0
            let ss = (ex["ss"] ?? ex["supersetId"]) as? String ?? ""

            list.append(PlannedExercise(
                exerciseId: exId, name: name, group: group,
                sets: sets, warmupSets: wu, reps: reps,
                weightKg: weight, restSec: rest,
                unilateral: uni, bodyweight: bw,
                timed: timed, targetSec: targetSec, supersetId: ss
            ))
        }

        return WorkoutPlan(
            id: id, title: title,
            warmupSec: warmup, cooldownSec: cooldown,
            transitionRestSec: trans, exercises: list
        )
    }

    // MARK: - Helpers

    private static func matchCatalogExercise(name: String) -> CatalogExercise? {
        let q = name.lowercased()
        return BuiltInCatalog.exercises.first { ex in
            ex.name.lowercased().contains(q)
                || q.contains(ex.name.lowercased())
                || (ex.nameRu?.lowercased().contains(q) ?? false)
                || (ex.namePl?.lowercased().contains(q) ?? false)
        }
    }

    private static func slugify(_ text: String) -> String {
        let allowed = CharacterSet.alphanumerics
        let cleaned = text.lowercased().unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let collapsed = String(cleaned).replacingOccurrences(of: "__+", with: "_", options: .regularExpression)
        let trimmed = collapsed.trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        return trimmed.isEmpty ? "custom_ex" : String(trimmed.prefix(24))
    }

    private static func fitCategoryName(_ category: UInt16) -> String {
        switch category {
        case 0: return "Bench Press"
        case 2: return "Core"
        case 6: return "Deadlift"
        case 7: return "Curl"
        case 12: return "Lateral Raise"
        case 13: return "Leg Curl"
        case 14: return "Leg Raise"
        case 15: return "Lunge"
        case 19: return "Plank"
        case 21: return "Pull-Up"
        case 22: return "Push-Up"
        case 23: return "Row"
        case 24: return "Shoulder Press"
        case 28: return "Squat"
        case 30: return "Triceps Extension"
        default: return "Strength Exercise"
        }
    }

    private static func decodeFitString(_ bytes: [UInt8]) -> String? {
        let valid = bytes.prefix { $0 != 0 }
        guard !valid.isEmpty else { return nil }
        return String(bytes: valid, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeUInt16(_ bytes: [UInt8], bigEndian: Bool) -> UInt16 {
        guard bytes.count >= 2 else { return 0xFFFF }
        return bigEndian
            ? (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
            : UInt16(bytes[0]) | (UInt16(bytes[1]) << 8)
    }

    private static func decodeUInt32(_ bytes: [UInt8], bigEndian: Bool) -> UInt32 {
        guard bytes.count >= 4 else { return 0 }
        if bigEndian {
            return (UInt32(bytes[0]) << 24) | (UInt32(bytes[1]) << 16) | (UInt32(bytes[2]) << 8) | UInt32(bytes[3])
        }
        return UInt32(bytes[0]) | (UInt32(bytes[1]) << 8) | (UInt32(bytes[2]) << 16) | (UInt32(bytes[3]) << 24)
    }

    private static func firstCapture(matching pattern: String, in text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              m.numberOfRanges > 1,
              m.range(at: 1).location != NSNotFound else { return nil }
        return ns.substring(with: m.range(at: 1))
    }

    private static func firstInt(matching pattern: String, in text: String) -> Int? {
        guard let s = firstCapture(matching: pattern, in: text) else { return nil }
        return Int(s)
    }

    private static func replacingRegex(_ pattern: String, in text: String, with replacement: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern, options: []) else { return text }
        let ns = text as NSString
        return re.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: replacement)
    }
}
