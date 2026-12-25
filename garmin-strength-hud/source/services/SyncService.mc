import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

class SyncService {

    public const STORAGE_KEY_SCHEDULE = "cached_schedule";
    public const STORAGE_KEY_LAST_SYNC = "last_sync_ts";
    public const STORAGE_KEY_WEIGHT_PREFIX = "w_";

    private var _bundle as WorkoutModels.ScheduleBundle;
    private var _syncCallback as (Method(success as Boolean, message as String) as Void)?;
    private var _isSyncing as Boolean = false;

    public function initialize() {
        _bundle = loadScheduleBundle();
    }

    public function getBundle() as WorkoutModels.ScheduleBundle {
        return _bundle;
    }

    public function isSyncing() as Boolean {
        return _isSyncing;
    }

    // Load cached schedule from Application.Storage or fall back to built-in 6-day workouts
    public function loadScheduleBundle() as WorkoutModels.ScheduleBundle {
        var raw = Application.Storage.getValue(STORAGE_KEY_SCHEDULE);
        if (raw instanceof Dictionary) {
            var parsed = parseScheduleDict(raw as Dictionary);
            if (parsed != null) {
                _bundle = parsed;
                return _bundle;
            }
        }
        var fallback = parseScheduleDict(DefaultSchedule.getRawSchedule());
        if (fallback != null) {
            _bundle = fallback;
            return _bundle;
        }
        _bundle = new WorkoutModels.ScheduleBundle();
        return _bundle;
    }

    // Build a fresh DayPlan instance with last-used weights loaded from Storage
    public function createSessionPlan(dayKey as String) as WorkoutModels.DayPlan {
        var source = _bundle.days.get(dayKey);
        if (source == null) {
            // Free gym fallback
            var freeList = [] as Array<WorkoutModels.PlannedExercise>;
            if (_bundle.catalog.size() > 0) {
                var first = _bundle.catalog[0];
                freeList.add(buildExerciseFromMachine(first, 4, 12, _bundle.defaultRestSec));
            }
            return new WorkoutModels.DayPlan("free", "Свободная трен.", 0, 0, 0, freeList);
        }

        var cloned = [] as Array<WorkoutModels.PlannedExercise>;
        var exCount = source.exercises.size();
        for (var i = 0; i < exCount; i++) {
            var e = source.exercises[i];
            var savedW = getSavedWeight(e.id, e.weightKg);
            cloned.add(new WorkoutModels.PlannedExercise(
                e.id,
                e.name,
                e.group,
                e.targetSets,
                e.targetReps,
                savedW,
                e.restSec,
                e.unilateral,
                e.bodyweight
            ));
        }
        return new WorkoutModels.DayPlan(
            source.dayKey,
            source.title,
            source.warmupSec,
            source.cooldownSec,
            source.transitionRestSec,
            cloned
        );
    }

    public function buildExerciseFromMachine(
        m as WorkoutModels.MachineDef,
        sets as Number,
        targetReps as Number,
        restSec as Number
    ) as WorkoutModels.PlannedExercise {
        var savedW = getSavedWeight(m.id, m.defaultWeight);
        return new WorkoutModels.PlannedExercise(
            m.id,
            m.name,
            m.group,
            sets,
            targetReps,
            savedW,
            restSec,
            m.unilateral,
            m.bodyweight
        );
    }

    // Persist and retrieve last working weight per exercise ID
    public function getSavedWeight(exerciseId as String, planWeight as Float) as Float {
        var stored = Application.Storage.getValue(STORAGE_KEY_WEIGHT_PREFIX + exerciseId);
        if (stored instanceof Float) {
            return stored;
        } else if (stored instanceof Number) {
            return stored.toFloat();
        }
        return planWeight;
    }

    public function saveWorkingWeight(exerciseId as String, weightKg as Float) as Void {
        if (weightKg > 0.0f) {
            Application.Storage.setValue(STORAGE_KEY_WEIGHT_PREFIX + exerciseId, weightKg);
        }
    }

    // Read configured settings with safe fallbacks
    public function getScheduleUrl() as String {
        try {
            var val = Application.Properties.getValue("scheduleUrl");
            if (val instanceof String) {
                return val;
            }
        } catch (ex) {
        }
        return "";
    }

    public function getConfiguredRestMode() as WorkoutModels.RestMode {
        try {
            var val = Application.Properties.getValue("restMode");
            if (val instanceof Number && val == 1) {
                return WorkoutModels.REST_MODE_FREE;
            }
        } catch (ex) {
        }
        return WorkoutModels.REST_MODE_COUNTDOWN;
    }

    public function setConfiguredRestMode(mode as WorkoutModels.RestMode) as Void {
        try {
            Application.Properties.setValue("restMode", mode as Number);
        } catch (ex) {
        }
    }

    public function getAutoRepEnabled() as Boolean {
        try {
            var val = Application.Properties.getValue("autoRepCount");
            if (val instanceof Boolean) {
                return val;
            }
        } catch (ex) {
        }
        return true;
    }

    public function setAutoRepEnabled(enabled as Boolean) as Void {
        try {
            Application.Properties.setValue("autoRepCount", enabled);
        } catch (ex) {
        }
    }

    public function getVoicePromptsEnabled() as Boolean {
        try {
            var val = Application.Properties.getValue("voicePrompts");
            if (val instanceof Boolean) {
                return val;
            }
        } catch (ex) {
        }
        return false;
    }

    public function setVoicePromptsEnabled(enabled as Boolean) as Void {
        try {
            Application.Properties.setValue("voicePrompts", enabled);
        } catch (ex) {
        }
    }

    public function getLastSyncLabel() as String {
        var ts = Application.Storage.getValue(STORAGE_KEY_LAST_SYNC);
        if (ts instanceof Number && ts > 0) {
            var moment = new Time.Moment(ts);
            var info = Time.Gregorian.info(moment, Time.FORMAT_SHORT);
            var day = 1;
            var rawDay = info.day;
            if (rawDay instanceof Number) { day = rawDay; }
            var month = 1;
            var rawMonth = info.month;
            if (rawMonth instanceof Number) { month = rawMonth; }
            var hour = 0;
            var rawHour = info.hour;
            if (rawHour instanceof Number) { hour = rawHour; }
            var min = 0;
            var rawMin = info.min;
            if (rawMin instanceof Number) { min = rawMin; }
            return day.format("%02d") + "." + month.format("%02d") + " " + hour.format("%02d") + ":" + min.format("%02d");
        }
        return "Встроен. (6 дн)";
    }

    // Trigger HTTPS JSON sync via Communications.makeWebRequest
    public function syncFromWeb(callback as Method(success as Boolean, message as String) as Void) as Void {
        if (_isSyncing) {
            return;
        }
        var url = getScheduleUrl();
        if (url.length() < 8) {
            callback.invoke(false, "Укажите URL в Connect IQ");
            return;
        }
        if (!System.getDeviceSettings().phoneConnected) {
            callback.invoke(false, "Нет связи с телефоном");
            return;
        }

        _isSyncing = true;
        _syncCallback = callback;

        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };

        Communications.makeWebRequest(url, null, options, method(:onSyncResponse));
    }

    public function onSyncResponse(
        responseCode as Number,
        data as Dictionary or String or Null
    ) as Void {
        _isSyncing = false;
        var cb = _syncCallback;
        _syncCallback = null;

        if (responseCode != 200) {
            var errMsg = formatCommError(responseCode);
            if (cb != null) {
                cb.invoke(false, errMsg);
            }
            return;
        }

        if (!(data instanceof Dictionary)) {
            if (cb != null) {
                cb.invoke(false, "Ошибка: не JSON объект");
            }
            return;
        }

        var parsed = parseScheduleDict(data);
        if (parsed == null) {
            if (cb != null) {
                cb.invoke(false, "Ошибка схемы JSON");
            }
            return;
        }

        // Save atomically into Storage
        Application.Storage.setValue(STORAGE_KEY_SCHEDULE, data as Application.Storage.ValueType);
        Application.Storage.setValue(STORAGE_KEY_LAST_SYNC, Time.now().value());
        _bundle = parsed;

        var dayCount = parsed.dayOrder.size();
        if (cb != null) {
            cb.invoke(true, "Синхр. ОК (" + dayCount.format("%d") + " дн)");
        }
    }

    private function formatCommError(code as Number) as String {
        if (code == Communications.BLE_CONNECTION_UNAVAILABLE || code == -104) {
            return "Err: Нет телефона (-104)";
        } else if (code == Communications.NETWORK_REQUEST_TIMED_OUT || code == -300) {
            return "Err: Таймаут (-300)";
        } else if (code == Communications.INVALID_HTTP_BODY_IN_NETWORK_RESPONSE || code == -400) {
            return "Err: Плохой JSON (-400)";
        } else if (code == Communications.NETWORK_RESPONSE_OUT_OF_MEMORY || code == -403) {
            return "Err: JSON > 8KB (-403)";
        }
        return "Err HTTP: " + code.format("%d");
    }

    // Validate and convert raw JSON Dictionary into typed ScheduleBundle
    private function parseScheduleDict(root as Dictionary) as WorkoutModels.ScheduleBundle? {
        if (!root.hasKey("days") || !root.hasKey("catalog")) {
            return null;
        }
        var rawCatalog = root.get("catalog");
        var rawDays = root.get("days");
        if (!(rawCatalog instanceof Array) || !(rawDays instanceof Dictionary)) {
            return null;
        }

        var bundle = new WorkoutModels.ScheduleBundle();
        bundle.defaultRestSec = WorkoutModels.parseNum(root, "defaultRestSec", 90);
        bundle.transitionRestSec = WorkoutModels.parseNum(root, "transitionRestSec", 240);
        bundle.warmupSec = WorkoutModels.parseNum(root, "warmupSec", 600);
        bundle.cooldownSec = WorkoutModels.parseNum(root, "cooldownSec", 900);

        // Parse catalog
        var catLen = rawCatalog.size();
        for (var i = 0; i < catLen; i++) {
            var item = rawCatalog[i];
            if (item instanceof Dictionary) {
                var id = WorkoutModels.parseStr(item, "id", "");
                if (id.length() > 0) {
                    var name = WorkoutModels.parseStr(item, "name", id);
                    var grp = WorkoutModels.parseStr(item, "group", "Зал");
                    var w = WorkoutModels.parseFloat(item, "weight", 0.0f);
                    var uni = WorkoutModels.parseBool(item, "unilateral", false);
                    var bw = WorkoutModels.parseBool(item, "bodyweight", false);
                    var m = new WorkoutModels.MachineDef(id, name, grp, w, uni, bw);
                    bundle.catalog.add(m);
                    bundle.catalogById.put(id, m);
                }
            }
        }

        // Parse days "1".."7" in deterministic order
        var orderedKeys = ["1", "2", "3", "4", "5", "6", "7"] as Array<String>;
        for (var d = 0; d < orderedKeys.size(); d++) {
            var key = orderedKeys[d];
            if (rawDays.hasKey(key)) {
                var dayObj = rawDays.get(key);
                if (dayObj instanceof Dictionary) {
                    var title = WorkoutModels.parseStr(dayObj, "title", "Day " + key);
                    var warmup = WorkoutModels.parseNum(dayObj, "warmupSec", bundle.warmupSec);
                    var cooldown = WorkoutModels.parseNum(dayObj, "cooldownSec", bundle.cooldownSec);
                    var trans = WorkoutModels.parseNum(dayObj, "transitionRestSec", bundle.transitionRestSec);
                    var exArray = [] as Array<WorkoutModels.PlannedExercise>;

                    var rawExList = dayObj.get("exercises");
                    if (rawExList instanceof Array) {
                        for (var j = 0; j < rawExList.size(); j++) {
                            var exDict = rawExList[j];
                            if (exDict instanceof Dictionary) {
                                var exId = WorkoutModels.parseStr(exDict, "id", "ex_" + j.format("%d"));
                                var catEntry = bundle.catalogById.get(exId);

                                var defName = (catEntry != null) ? catEntry.name : exId;
                                var defGrp = (catEntry != null) ? catEntry.group : "Зал";
                                var defW = (catEntry != null) ? catEntry.defaultWeight : 0.0f;
                                var defUni = (catEntry != null) ? catEntry.unilateral : false;
                                var defBw = (catEntry != null) ? catEntry.bodyweight : false;

                                var exName = WorkoutModels.parseStr(exDict, "name", defName);
                                var exGrp = WorkoutModels.parseStr(exDict, "group", defGrp);
                                var sets = WorkoutModels.parseNum(exDict, "sets", 4);
                                var reps = WorkoutModels.parseNum(exDict, "targetReps", 12);
                                var weight = WorkoutModels.parseFloat(exDict, "weight", defW);
                                var rest = WorkoutModels.parseNum(exDict, "restSec", bundle.defaultRestSec);
                                var uni = WorkoutModels.parseBool(exDict, "unilateral", defUni);
                                var bw = WorkoutModels.parseBool(exDict, "bodyweight", defBw);

                                exArray.add(new WorkoutModels.PlannedExercise(
                                    exId, exName, exGrp, sets, reps, weight, rest, uni, bw
                                ));
                            }
                        }
                    }

                    if (exArray.size() > 0) {
                        var plan = new WorkoutModels.DayPlan(key, title, warmup, cooldown, trans, exArray);
                        bundle.days.put(key, plan);
                        bundle.dayOrder.add(key);
                    }
                }
            }
        }

        if (bundle.dayOrder.size() == 0 && bundle.catalog.size() == 0) {
            return null;
        }
        return bundle;
    }
}
