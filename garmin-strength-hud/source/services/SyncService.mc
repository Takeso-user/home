import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

class BleTransmitListener extends Communications.ConnectionListener {

    private var _sync as SyncService;

    public function initialize(sync as SyncService) {
        ConnectionListener.initialize();
        _sync = sync;
    }

    public function onComplete() as Void {
        _sync.onBleTransmitDone(true);
    }

    public function onError() as Void {
        _sync.onBleTransmitDone(false);
    }
}

class SyncService {

    public const APP_VERSION = "2.2.0";
    public const DEFAULT_API_BASE = "https://strengthhud.link";

    public const STORAGE_KEY_INDEX = "idx_workouts";
    public const STORAGE_KEY_PLAN_PREFIX = "plan_";
    public const STORAGE_KEY_CAT_PREFIX = "cat_";
    public const STORAGE_KEY_WEIGHT_PREFIX = "w_";
    public const STORAGE_KEY_PENDING_LOGS = "pending_log_ids";
    public const STORAGE_KEY_LOG_PREFIX = "log_";
    public const STORAGE_KEY_CHECKPOINT = "crash_checkpoint";
    public const STORAGE_KEY_LEGACY_SCHEDULE = "cached_schedule";

    private const MAX_PENDING_LOGS = 5;
    private const MAX_LOG_SETS = 25;
    private const CAT_CHUNK_SIZE = 15;
    private const BLE_SYNC_TIMEOUT_SEC = 20;

    private var _bundle as WorkoutModels.ScheduleBundle;
    private var _syncCallback as (Method(success as Boolean, message as String) as Void)?;
    private var _pairCallback as (Method(success as Boolean, codeOrErr as String, paired as Boolean) as Void)?;
    private var _bundleChangedCallback as (Method(message as String) as Void)?;
    private var _isWebSyncing as Boolean = false;
    private var _isPairing as Boolean = false;
    private var _cloudLogInFlight as Boolean = false;
    private var _cloudLogIdInFlight as String = "";

    // BLE Protocol v2 state
    private var _bleListener as BleTransmitListener?;
    private var _bleOutQueue as Array<Dictionary>;
    private var _bleTxInFlight as Boolean = false;
    private var _bleTestSink as (Method(payload as Dictionary) as Void)?;
    private var _logSeq as Number = 0;
    private var _bleSyncActive as Boolean = false;
    private var _bleSyncId as String = "";
    private var _bleSyncStartedAt as Number = 0;
    private var _blePendingDefaultRest as Number = 90;
    private var _blePendingTransRest as Number = 120;
    private var _blePendingWarmup as Number = 0;
    private var _blePendingCooldown as Number = 0;
    private var _blePendingCatChunks as Number = 0;

    public function initialize() {
        _bleOutQueue = [] as Array<Dictionary>;
        _bleListener = new BleTransmitListener(self);
        _bundle = loadScheduleBundle();
    }

    public function setBundleChangedCallback(cb as (Method(message as String) as Void)?) as Void {
        _bundleChangedCallback = cb;
    }

    public function getBundle() as WorkoutModels.ScheduleBundle {
        return _bundle;
    }

    public function isSyncing() as Boolean {
        return _isWebSyncing;
    }

    public function isBleSyncInProgress() as Boolean {
        if (!_bleSyncActive) {
            return false;
        }
        if ((Time.now().value() - _bleSyncStartedAt) > BLE_SYNC_TIMEOUT_SEC) {
            _bleSyncActive = false;
            return false;
        }
        return true;
    }

    // =========================================================================
    // BLE PROTOCOL V2: Phone <-> Watch Half-Duplex Transport
    // =========================================================================

    public function registerBleListener() as Void {
        if (Communications has :registerForPhoneAppMessages) {
            try {
                Communications.registerForPhoneAppMessages(method(:onPhoneAppMessage));
            } catch (ex) {
            }
        }
    }

    public function onPhoneAppMessage(msg as Communications.PhoneAppMessage) as Void {
        var raw = msg.data;
        if (!(raw instanceof Dictionary)) {
            return;
        }
        processIncomingBleData(raw as Dictionary);
    }

    public function processIncomingBleData(data as Dictionary) as Void {
        var msgType = WorkoutModels.parseStr(data, "type", "");

        if (msgType.equals("ping")) {
            handlePing();
        } else if (msgType.equals("sync_begin")) {
            handleBleSyncBegin(data);
        } else if (msgType.equals("sync_plan")) {
            handleBleSyncPlan(data);
        } else if (msgType.equals("sync_catalog")) {
            handleBleSyncCatalog(data);
        } else if (msgType.equals("sync_end")) {
            handleBleSyncEnd(data);
        } else if (msgType.equals("log_ack")) {
            handleLogAck(data);
        } else if (msgType.equals("request_logs")) {
            flushNextPendingLog();
        }
    }

    public function getPendingLogCount() as Number {
        return getPendingLogIds().size();
    }

    private function handlePing() as Void {
        var pending = getPendingLogIds();
        var pong = {
            "v" => 2,
            "type" => "pong",
            "appVer" => APP_VERSION,
            "watchId" => LicenseService.getWatchId(),
            "isPro" => LicenseService.isPro(),
            "planCount" => _bundle.dayOrder.size(),
            "pendingLogs" => pending.size(),
            "unit" => I18n.getUnitCode(),
            "ts" => Time.now().value()
        };
        enqueueBleSend(pong);
        if (pending.size() > 0 && !isBleSyncInProgress()) {
            flushNextPendingLog();
        }
    }

    private function handleBleSyncBegin(data as Dictionary) as Void {
        var syncId = WorkoutModels.parseStr(data, "syncId", "");
        var seq = WorkoutModels.parseNum(data, "seq", 0);
        if (syncId.length() == 0) {
            sendSyncAck(syncId, seq, false, "missing_sync_id");
            return;
        }

        _bleSyncActive = true;
        _bleSyncId = syncId;
        _bleSyncStartedAt = Time.now().value();
        _blePendingDefaultRest = WorkoutModels.parseNum(data, "defaultRestSec", 90);
        _blePendingTransRest = WorkoutModels.parseNum(data, "transitionRestSec", 120);
        _blePendingWarmup = WorkoutModels.parseNum(data, "warmupSec", 0);
        _blePendingCooldown = WorkoutModels.parseNum(data, "cooldownSec", 0);
        _blePendingCatChunks = WorkoutModels.parseNum(data, "catChunks", 0);

        var unitPref = WorkoutModels.parseStr(data, "unitPref", "");
        if (unitPref.equals("kg")) {
            I18n.setWeightUnitPref(1);
        } else if (unitPref.equals("lb")) {
            I18n.setWeightUnitPref(2);
        } else if (unitPref.equals("auto")) {
            I18n.setWeightUnitPref(0);
        }

        sendSyncAck(syncId, seq, true, "");
    }

    private function handleBleSyncPlan(data as Dictionary) as Void {
        var syncId = WorkoutModels.parseStr(data, "syncId", "");
        var seq = WorkoutModels.parseNum(data, "seq", 0);
        if (!_bleSyncActive || !syncId.equals(_bleSyncId)) {
            sendSyncAck(syncId, seq, false, "sync_not_active");
            return;
        }
        _bleSyncStartedAt = Time.now().value();

        var planObj = data.get("plan");
        if (!(planObj instanceof Dictionary)) {
            sendSyncAck(syncId, seq, false, "invalid_plan");
            return;
        }
        var planDict = planObj as Dictionary;
        var planId = WorkoutModels.parseStr(planDict, "id", "");
        if (planId.length() == 0) {
            sendSyncAck(syncId, seq, false, "missing_plan_id");
            return;
        }

        try {
            Application.Storage.setValue(STORAGE_KEY_PLAN_PREFIX + planId, planDict as Application.Storage.ValueType);
            sendSyncAck(syncId, seq, true, "");
        } catch (ex) {
            sendSyncAck(syncId, seq, false, "storage_write_failed");
        }
    }

    private function handleBleSyncCatalog(data as Dictionary) as Void {
        var syncId = WorkoutModels.parseStr(data, "syncId", "");
        var seq = WorkoutModels.parseNum(data, "seq", 0);
        if (!_bleSyncActive || !syncId.equals(_bleSyncId)) {
            sendSyncAck(syncId, seq, false, "sync_not_active");
            return;
        }
        _bleSyncStartedAt = Time.now().value();

        var chunkIdx = WorkoutModels.parseNum(data, "chunkIdx", 0);
        var items = data.get("items");
        if (!(items instanceof Array)) {
            sendSyncAck(syncId, seq, false, "invalid_catalog");
            return;
        }

        try {
            Application.Storage.setValue(STORAGE_KEY_CAT_PREFIX + chunkIdx.format("%d"), items as Application.Storage.ValueType);
            sendSyncAck(syncId, seq, true, "");
        } catch (ex) {
            sendSyncAck(syncId, seq, false, "storage_write_failed");
        }
    }

    private function handleBleSyncEnd(data as Dictionary) as Void {
        var syncId = WorkoutModels.parseStr(data, "syncId", "");
        var seq = WorkoutModels.parseNum(data, "seq", 0);
        if (!_bleSyncActive || !syncId.equals(_bleSyncId)) {
            sendSyncAck(syncId, seq, false, "sync_not_active");
            return;
        }

        var rawIds = data.get("planIds");
        var newIds = [] as Array<String>;
        if (rawIds instanceof Array) {
            for (var i = 0; i < rawIds.size(); i++) {
                if (rawIds[i] instanceof String) {
                    newIds.add(rawIds[i] as String);
                }
            }
        }

        // Remove stale plans that are no longer in planIds
        cleanupStalePlans(newIds);

        var idx = {
            "v" => 2,
            "defaultRestSec" => _blePendingDefaultRest,
            "transitionRestSec" => _blePendingTransRest,
            "warmupSec" => _blePendingWarmup,
            "cooldownSec" => _blePendingCooldown,
            "planIds" => newIds,
            "catChunks" => _blePendingCatChunks,
            "source" => "ble",
            "ts" => Time.now().value()
        };

        try {
            Application.Storage.setValue(STORAGE_KEY_INDEX, idx as Application.Storage.ValueType);
            _bleSyncActive = false;
            _bundle = loadScheduleBundle();
            sendSyncAck(syncId, seq, true, "");

            if (_bundleChangedCallback != null) {
                _bundleChangedCallback.invoke(I18n.str(Rez.Strings.SyncBleReceived));
            }
            WatchUi.requestUpdate();
        } catch (ex) {
            _bleSyncActive = false;
            sendSyncAck(syncId, seq, false, "index_commit_failed");
        }
    }

    private function sendSyncAck(syncId as String, seq as Number, ok as Boolean, err as String) as Void {
        var ack = {
            "v" => 2,
            "type" => "ack",
            "syncId" => syncId,
            "seq" => seq,
            "ok" => ok,
            "err" => err
        };
        enqueueBleSend(ack);
    }

    public function setBleTestSink(sink as (Method(payload as Dictionary) as Void)?) as Void {
        _bleTestSink = sink;
    }

    public function enqueueBleSend(payload as Dictionary) as Void {
        var sink = _bleTestSink;
        if (sink != null) {
            sink.invoke(payload);
            return;
        }
        if (!(Communications has :transmit)) {
            return;
        }
        if (!System.getDeviceSettings().phoneConnected) {
            return;
        }
        if (_bleOutQueue.size() < 8) {
            _bleOutQueue.add(payload);
        }
        drainBleQueue();
    }

    private function drainBleQueue() as Void {
        if (_bleTxInFlight || _bleOutQueue.size() == 0) {
            return;
        }
        if (!System.getDeviceSettings().phoneConnected) {
            _bleOutQueue = [] as Array<Dictionary>;
            return;
        }
        var listener = _bleListener;
        if (listener == null) {
            return;
        }
        var nextPayload = _bleOutQueue[0];
        var rest = [] as Array<Dictionary>;
        for (var i = 1; i < _bleOutQueue.size(); i++) {
            rest.add(_bleOutQueue[i]);
        }
        _bleOutQueue = rest;
        _bleTxInFlight = true;

        try {
            Communications.transmit(
                nextPayload as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>,
                null,
                listener
            );
        } catch (ex) {
            _bleTxInFlight = false;
        }
    }

    public function onBleTransmitDone(success as Boolean) as Void {
        _bleTxInFlight = false;
        if (_bleOutQueue.size() > 0) {
            drainBleQueue();
        }
    }

    // =========================================================================
    // OFFLINE WORKOUT LOG QUEUE (Watch -> Companion Diary)
    // =========================================================================

    public function enqueueWorkoutLog(
        plan as WorkoutModels.DayPlan,
        startedAtSec as Number,
        totalDurSec as Number,
        completedSets as Array<WorkoutModels.CompletedSet>,
        totalReps as Number,
        totalVolumeKg as Float
    ) as Void {
        var nowSec = Time.now().value();
        _logSeq += 1;
        var logId = "log_" + nowSec.format("%d") + "_" + _logSeq.format("%d");

        var setDicts = [] as Array<Dictionary>;
        var limit = completedSets.size();
        if (limit > MAX_LOG_SETS) {
            limit = MAX_LOG_SETS;
        }
        for (var i = 0; i < limit; i++) {
            setDicts.add(completedSets[i].toLogDict());
        }

        var snap = AdaptiveCoach.getReadinessSnapshot();
        var payload = {
            "v" => 2,
            "type" => "workout_log",
            "logId" => logId,
            "planId" => plan.dayKey,
            "title" => plan.title,
            "startedAt" => startedAtSec,
            "durSec" => totalDurSec,
            "totalSets" => completedSets.size(),
            "totalReps" => totalReps,
            "totalVolKg" => totalVolumeKg,
            "unit" => I18n.getUnitCode(),
            "deload" => plan.isDeloadSession,
            "biometrics" => snap.toLogDict(),
            "sets" => setDicts
        };

        var ids = getPendingLogIds();
        // Evict oldest if queue is full
        while (ids.size() >= MAX_PENDING_LOGS) {
            var oldest = ids[0];
            Application.Storage.deleteValue(STORAGE_KEY_LOG_PREFIX + oldest);
            var trimmed = [] as Array<String>;
            for (var k = 1; k < ids.size(); k++) {
                trimmed.add(ids[k]);
            }
            ids = trimmed;
        }

        try {
            Application.Storage.setValue(STORAGE_KEY_LOG_PREFIX + logId, payload as Application.Storage.ValueType);
            ids.add(logId);
            Application.Storage.setValue(STORAGE_KEY_PENDING_LOGS, ids as Application.Storage.ValueType);
        } catch (ex) {
            return;
        }

        if (!isBleSyncInProgress()) {
            flushNextPendingLog();
        }
        uploadPendingLogToCloud();
    }

    /**
     * Pushes the oldest queued workout log to Railway Cloud Sync API (`POST /v1/watch/log`)
     * so Web-only users (without iOS/Android BLE companion) still receive workout history.
     * Does NOT delete the log from BLE queue unless acknowledged, or keeps it until synced.
     */
    public function uploadPendingLogToCloud() as Void {
        if (_bleTestSink != null || _cloudLogInFlight) {
            return;
        }
        if (!System.getDeviceSettings().phoneConnected) {
            return;
        }
        var ids = getPendingLogIds();
        if (ids.size() == 0) {
            return;
        }
        var firstId = ids[0];
        var raw = Application.Storage.getValue(STORAGE_KEY_LOG_PREFIX + firstId);
        if (!(raw instanceof Dictionary)) {
            return;
        }
        var logDict = raw as Dictionary;
        if (WorkoutModels.parseBool(logDict, "cloudSent", false)) {
            return;
        }

        _cloudLogInFlight = true;
        _cloudLogIdInFlight = firstId;

        var url = getApiBaseUrl() + "/v1/watch/log";
        var params = {
            "watchId" => LicenseService.getWatchId(),
            "log" => logDict
        };
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => { "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        try {
            Communications.makeWebRequest(url, params, options, method(:onCloudLogResponse));
        } catch (ex) {
            _cloudLogInFlight = false;
            _cloudLogIdInFlight = "";
        }
    }

    public function onCloudLogResponse(
        responseCode as Number,
        data as Dictionary or String or Null
    ) as Void {
        var uploadedId = _cloudLogIdInFlight;
        _cloudLogInFlight = false;
        _cloudLogIdInFlight = "";

        if (responseCode == 200 && uploadedId.length() > 0) {
            var raw = Application.Storage.getValue(STORAGE_KEY_LOG_PREFIX + uploadedId);
            if (raw instanceof Dictionary) {
                var logDict = raw as Dictionary;
                logDict.put("cloudSent", true);
                try {
                    Application.Storage.setValue(STORAGE_KEY_LOG_PREFIX + uploadedId, logDict as Application.Storage.ValueType);
                } catch (ex) {
                }
            }
            if (data instanceof Dictionary) {
                var lic = (data as Dictionary).get("license");
                if (lic instanceof Dictionary) {
                    LicenseService.applyServerLicense(lic as Dictionary);
                }
            }
        }
    }

    public function flushNextPendingLog() as Void {
        if (isBleSyncInProgress()) {
            return;
        }
        if (_bleTestSink == null && !System.getDeviceSettings().phoneConnected) {
            return;
        }
        var ids = getPendingLogIds();
        if (ids.size() == 0) {
            return;
        }
        var firstId = ids[0];
        var raw = Application.Storage.getValue(STORAGE_KEY_LOG_PREFIX + firstId);
        if (raw instanceof Dictionary) {
            enqueueBleSend(raw as Dictionary);
        } else {
            removePendingLogId(firstId);
        }
    }

    private function handleLogAck(data as Dictionary) as Void {
        var logId = WorkoutModels.parseStr(data, "logId", "");
        if (logId.length() == 0) {
            return;
        }
        removePendingLogId(logId);
        flushNextPendingLog();
    }

    private function getPendingLogIds() as Array<String> {
        var result = [] as Array<String>;
        var raw = Application.Storage.getValue(STORAGE_KEY_PENDING_LOGS);
        if (raw instanceof Array) {
            for (var i = 0; i < raw.size(); i++) {
                if (raw[i] instanceof String) {
                    result.add(raw[i] as String);
                }
            }
        }
        return result;
    }

    private function removePendingLogId(logId as String) as Void {
        Application.Storage.deleteValue(STORAGE_KEY_LOG_PREFIX + logId);
        var ids = getPendingLogIds();
        var next = [] as Array<String>;
        for (var i = 0; i < ids.size(); i++) {
            if (!ids[i].equals(logId)) {
                next.add(ids[i]);
            }
        }
        Application.Storage.setValue(STORAGE_KEY_PENDING_LOGS, next as Application.Storage.ValueType);
    }

    // =========================================================================
    // CRASH RECOVERY CHECKPOINT
    // =========================================================================

    public function saveCheckpoint(
        plan as WorkoutModels.DayPlan,
        startedAtSec as Number,
        totalWorkoutSec as Number,
        exerciseIdx as Number,
        state as WorkoutModels.WorkoutState,
        lastSetDur as Number,
        lastRestDur as Number,
        completedSets as Array<WorkoutModels.CompletedSet>
    ) as Void {
        var setArr = [] as Array<Dictionary>;
        var limit = completedSets.size();
        if (limit > MAX_LOG_SETS) {
            limit = MAX_LOG_SETS;
        }
        for (var i = 0; i < limit; i++) {
            setArr.add(completedSets[i].toLogDict());
        }
        var cp = {
            "v" => 2,
            "startedAt" => startedAtSec,
            "totalSec" => totalWorkoutSec,
            "exIdx" => exerciseIdx,
            "st" => state as Number,
            "lsd" => lastSetDur,
            "lrd" => lastRestDur,
            "plan" => plan.toCheckpointDict(),
            "sets" => setArr
        };
        try {
            Application.Storage.setValue(STORAGE_KEY_CHECKPOINT, cp as Application.Storage.ValueType);
        } catch (ex) {
        }
    }

    public function hasCheckpoint() as Boolean {
        var raw = Application.Storage.getValue(STORAGE_KEY_CHECKPOINT);
        return (raw instanceof Dictionary);
    }

    public function loadCheckpoint() as Dictionary? {
        var raw = Application.Storage.getValue(STORAGE_KEY_CHECKPOINT);
        if (raw instanceof Dictionary) {
            return raw as Dictionary;
        }
        return null;
    }

    public function clearCheckpoint() as Void {
        Application.Storage.deleteValue(STORAGE_KEY_CHECKPOINT);
    }

    public function parseCheckpointPlan(planDict as Dictionary) as WorkoutModels.DayPlan? {
        return parseSinglePlan(planDict, _bundle, true);
    }

    public function parseCheckpointSets(rawSets as Array) as Array<WorkoutModels.CompletedSet> {
        var result = [] as Array<WorkoutModels.CompletedSet>;
        for (var i = 0; i < rawSets.size(); i++) {
            var item = rawSets[i];
            if (item instanceof Dictionary) {
                var d = item as Dictionary;
                result.add(new WorkoutModels.CompletedSet(
                    WorkoutModels.parseNum(d, "exIdx", 0),
                    WorkoutModels.parseStr(d, "exId", ""),
                    WorkoutModels.parseStr(d, "exName", ""),
                    WorkoutModels.parseNum(d, "set", 1),
                    WorkoutModels.parseNum(d, "reps", 0),
                    WorkoutModels.parseFloat(d, "w", 0.0f),
                    WorkoutModels.parseNum(d, "dur", 0),
                    WorkoutModels.parseNum(d, "rest", 0),
                    WorkoutModels.parseBool(d, "bw", false),
                    WorkoutModels.parseBool(d, "wu", false),
                    WorkoutModels.parseBool(d, "tm", false)
                ));
            }
        }
        return result;
    }

    // =========================================================================
    // SHARDED STORAGE LOAD / SAVE & LOCAL TEMPLATE PERSISTENCE
    // =========================================================================

    public function loadScheduleBundle() as WorkoutModels.ScheduleBundle {
        // 1. Try sharded v2 index in Application.Storage
        var idxRaw = Application.Storage.getValue(STORAGE_KEY_INDEX);
        if (idxRaw instanceof Dictionary) {
            var sharded = loadFromShardedIndex(idxRaw as Dictionary);
            if (sharded != null) {
                _bundle = sharded;
                return _bundle;
            }
        }

        // 2. Migrate legacy v1 monolithic cache if present
        var legacyRaw = Application.Storage.getValue(STORAGE_KEY_LEGACY_SCHEDULE);
        if (legacyRaw instanceof Dictionary) {
            var legacyParsed = parseScheduleDict(legacyRaw as Dictionary);
            if (legacyParsed != null) {
                saveBundleSharded(legacyParsed, "web");
                Application.Storage.deleteValue(STORAGE_KEY_LEGACY_SCHEDULE);
                _bundle = legacyParsed;
                return _bundle;
            }
        }

        // 3. Built-in 4 international templates + 30-exercise catalog
        var fallback = parseScheduleDict(DefaultSchedule.getRawSchedule());
        if (fallback != null) {
            _bundle = fallback;
            return _bundle;
        }

        _bundle = new WorkoutModels.ScheduleBundle();
        return _bundle;
    }

    private function loadFromShardedIndex(idx as Dictionary) as WorkoutModels.ScheduleBundle? {
        var bundle = new WorkoutModels.ScheduleBundle();
        bundle.goal = WorkoutModels.parseStr(idx, "goal", "fat_loss");
        bundle.defaultRestSec = WorkoutModels.parseNum(idx, "defaultRestSec", 90);
        bundle.transitionRestSec = WorkoutModels.parseNum(idx, "transitionRestSec", 120);
        bundle.warmupSec = WorkoutModels.parseNum(idx, "warmupSec", 0);
        bundle.cooldownSec = WorkoutModels.parseNum(idx, "cooldownSec", 0);

        // Load sharded catalog chunks
        var catChunks = WorkoutModels.parseNum(idx, "catChunks", 0);
        for (var c = 0; c < catChunks; c++) {
            var chunk = Application.Storage.getValue(STORAGE_KEY_CAT_PREFIX + c.format("%d"));
            if (chunk instanceof Array) {
                parseCatalogArray(chunk as Array, bundle);
            }
        }

        // If custom catalog was empty, seed built-in catalog so "Add Exercise" always works
        if (bundle.catalog.size() == 0) {
            var defRaw = DefaultSchedule.getRawSchedule();
            var defCat = defRaw.get("catalog");
            if (defCat instanceof Array) {
                parseCatalogArray(defCat as Array, bundle);
            }
        }

        // Load individual workout plans
        var rawIds = idx.get("planIds");
        if (rawIds instanceof Array) {
            for (var i = 0; i < rawIds.size(); i++) {
                var pid = rawIds[i];
                if (pid instanceof String) {
                    var rawPlan = Application.Storage.getValue(STORAGE_KEY_PLAN_PREFIX + (pid as String));
                    if (rawPlan instanceof Dictionary) {
                        var plan = parseSinglePlan(rawPlan as Dictionary, bundle, false);
                        if (plan != null) {
                            bundle.days.put(plan.dayKey, plan);
                            bundle.dayOrder.add(plan.dayKey);
                        }
                    }
                }
            }
        }

        if (bundle.dayOrder.size() == 0) {
            return null;
        }
        return bundle;
    }

    private function saveBundleSharded(bundle as WorkoutModels.ScheduleBundle, source as String) as Void {
        var planIds = [] as Array<String>;
        for (var i = 0; i < bundle.dayOrder.size(); i++) {
            var key = bundle.dayOrder[i];
            var plan = bundle.days.get(key);
            if (plan != null) {
                Application.Storage.setValue(STORAGE_KEY_PLAN_PREFIX + key, plan.toPlanDict() as Application.Storage.ValueType);
                planIds.add(key);
            }
        }

        cleanupStalePlans(planIds);

        // Shard catalog into chunks of CAT_CHUNK_SIZE
        var catLen = bundle.catalog.size();
        var chunkIdx = 0;
        var pos = 0;
        while (pos < catLen) {
            var chunk = [] as Array<Dictionary>;
            var end = pos + CAT_CHUNK_SIZE;
            if (end > catLen) {
                end = catLen;
            }
            for (var j = pos; j < end; j++) {
                chunk.add(bundle.catalog[j].toDict());
            }
            Application.Storage.setValue(STORAGE_KEY_CAT_PREFIX + chunkIdx.format("%d"), chunk as Application.Storage.ValueType);
            chunkIdx += 1;
            pos = end;
        }

        var idx = {
            "v" => 2,
            "goal" => bundle.goal,
            "defaultRestSec" => bundle.defaultRestSec,
            "transitionRestSec" => bundle.transitionRestSec,
            "warmupSec" => bundle.warmupSec,
            "cooldownSec" => bundle.cooldownSec,
            "planIds" => planIds,
            "catChunks" => chunkIdx,
            "source" => source,
            "ts" => Time.now().value()
        };
        Application.Storage.setValue(STORAGE_KEY_INDEX, idx as Application.Storage.ValueType);
    }

    // Save live-edited workout plan on the watch back into local sharded storage
    public function savePlanLocally(plan as WorkoutModels.DayPlan) as Void {
        var saveKey = plan.dayKey;
        var saveTitle = plan.title;
        if (saveKey.equals("free")) {
            saveKey = "custom_free";
            saveTitle = I18n.str(Rez.Strings.LaunchFreeTitle) + " *";
        }
        var copyEx = [] as Array<WorkoutModels.PlannedExercise>;
        for (var i = 0; i < plan.exercises.size(); i++) {
            var e = plan.exercises[i];
            copyEx.add(new WorkoutModels.PlannedExercise(
                e.id, e.name, e.group, e.targetSets, e.warmupSets, e.targetReps,
                e.weightKg, e.restSec, e.unilateral, e.bodyweight, e.timed, e.targetSec, e.supersetId
            ));
        }
        var cleanPlan = new WorkoutModels.DayPlan(
            saveKey, saveTitle, plan.warmupSec, plan.cooldownSec, plan.transitionRestSec, copyEx
        );

        _bundle.days.put(saveKey, cleanPlan);
        var exists = false;
        for (var k = 0; k < _bundle.dayOrder.size(); k++) {
            if (_bundle.dayOrder[k].equals(saveKey)) {
                exists = true;
                break;
            }
        }
        if (!exists) {
            _bundle.dayOrder.add(saveKey);
        }

        saveBundleSharded(_bundle, "local");
    }

    private function cleanupStalePlans(newIds as Array<String>) as Void {
        var oldIdx = Application.Storage.getValue(STORAGE_KEY_INDEX);
        if (!(oldIdx instanceof Dictionary)) {
            return;
        }
        var oldIds = (oldIdx as Dictionary).get("planIds");
        if (!(oldIds instanceof Array)) {
            return;
        }
        for (var i = 0; i < oldIds.size(); i++) {
            var oid = oldIds[i];
            if (oid instanceof String) {
                var keep = false;
                for (var j = 0; j < newIds.size(); j++) {
                    if (newIds[j].equals(oid as String)) {
                        keep = true;
                        break;
                    }
                }
                if (!keep) {
                    Application.Storage.deleteValue(STORAGE_KEY_PLAN_PREFIX + (oid as String));
                }
            }
        }
    }

    // Build a fresh DayPlan instance with last-used weights loaded from Storage
    public function createSessionPlan(planId as String) as WorkoutModels.DayPlan {
        var source = _bundle.days.get(planId);
        if (source == null) {
            var freeList = [] as Array<WorkoutModels.PlannedExercise>;
            if (_bundle.catalog.size() > 0) {
                var first = _bundle.catalog[0];
                freeList.add(buildExerciseFromMachine(first, 4, 12, _bundle.defaultRestSec));
            }
            return new WorkoutModels.DayPlan("free", I18n.str(Rez.Strings.LaunchFreeTitle), 0, 0, 0, freeList);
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
                e.warmupSets,
                e.targetReps,
                savedW,
                e.restSec,
                e.unilateral,
                e.bodyweight,
                e.timed,
                e.targetSec,
                e.supersetId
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
            0,
            targetReps,
            savedW,
            restSec,
            m.unilateral,
            m.bodyweight,
            m.timed,
            m.targetSec,
            ""
        );
    }

    // Persist and retrieve last working weight per exercise ID (canonical kg)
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

    // =========================================================================
    // SETTINGS ACCESSORS
    // =========================================================================

    public function getSyncCode() as String {
        try {
            var val = Application.Properties.getValue("syncCode");
            if (val instanceof String) {
                return val;
            }
        } catch (ex) {
        }
        return "";
    }

    public function getApiBaseUrl() as String {
        try {
            var val = Application.Properties.getValue("apiBaseUrl");
            if (val instanceof String && val.length() >= 8) {
                return val;
            }
        } catch (ex) {
        }
        return DEFAULT_API_BASE;
    }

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

    public function getAutoStartMotionEnabled() as Boolean {
        try {
            var val = Application.Properties.getValue("autoStartMotion");
            if (val instanceof Boolean) {
                return val;
            }
        } catch (ex) {
        }
        return true;
    }

    public function setAutoStartMotionEnabled(enabled as Boolean) as Void {
        try {
            Application.Properties.setValue("autoStartMotion", enabled);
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
        var idxRaw = Application.Storage.getValue(STORAGE_KEY_INDEX);
        if (idxRaw instanceof Dictionary) {
            var idx = idxRaw as Dictionary;
            var ts = WorkoutModels.parseNum(idx, "ts", 0);
            var src = WorkoutModels.parseStr(idx, "source", "");
            if (ts > 0) {
                var moment = new Time.Moment(ts);
                var info = Time.Gregorian.info(moment, Time.FORMAT_SHORT);
                var day = (info.day instanceof Number) ? (info.day as Number) : 1;
                var month = (info.month instanceof Number) ? (info.month as Number) : 1;
                var hour = (info.hour instanceof Number) ? (info.hour as Number) : 0;
                var min = (info.min instanceof Number) ? (info.min as Number) : 0;
                var prefix = src.equals("ble") ? "BLE " : "";
                return prefix + day.format("%02d") + "." + month.format("%02d") + " " + hour.format("%02d") + ":" + min.format("%02d");
            }
        }
        return I18n.str(Rez.Strings.LaunchBuiltIn) + " (" + _bundle.dayOrder.size().format("%d") + ")";
    }

    // =========================================================================
    // WATCH-FIRST HARDWARE PAIRING & HTTPS CLOUD SYNC
    // =========================================================================

    public function startWatchPairing(
        callback as Method(success as Boolean, codeOrErr as String, paired as Boolean) as Void
    ) as Void {
        if (_isPairing) {
            return;
        }
        if (!System.getDeviceSettings().phoneConnected) {
            callback.invoke(false, I18n.str(Rez.Strings.SyncNoPhone), false);
            return;
        }

        _isPairing = true;
        _pairCallback = callback;

        var url = getApiBaseUrl() + "/v1/watch/pair/start";
        var params = {
            "watchId" => LicenseService.getWatchId(),
            "appVer" => APP_VERSION
        };
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => { "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, params, options, method(:onPairResponse));
    }

    public function onPairResponse(
        responseCode as Number,
        data as Dictionary or String or Null
    ) as Void {
        _isPairing = false;
        var cb = _pairCallback;
        _pairCallback = null;

        if (responseCode != 200 || !(data instanceof Dictionary)) {
            if (cb != null) {
                cb.invoke(false, formatCommError(responseCode), false);
            }
            return;
        }

        var d = data as Dictionary;
        var lic = d.get("license");
        if (lic instanceof Dictionary) {
            LicenseService.applyServerLicense(lic as Dictionary);
        }
        var code = WorkoutModels.parseStr(d, "pairCode", "");
        var paired = WorkoutModels.parseBool(d, "paired", false);
        if (cb != null) {
            cb.invoke(code.length() > 0, code.length() > 0 ? code : I18n.str(Rez.Strings.SyncNotJson), paired);
        }
    }

    public function syncFromWeb(callback as Method(success as Boolean, message as String) as Void) as Void {
        if (_isWebSyncing) {
            return;
        }

        var url = getScheduleUrl();
        if (url.length() < 8) {
            var code = getSyncCode();
            var base = getApiBaseUrl();
            if (code.length() >= 4) {
                url = base + "/v1/sync-bundle/" + code;
            } else {
                // Watch-First Hardware Sync: zero manual settings required!
                url = base + "/v1/watch/sync?watchId=" + LicenseService.getWatchId();
            }
        }

        if (!System.getDeviceSettings().phoneConnected) {
            callback.invoke(false, I18n.str(Rez.Strings.SyncNoPhone));
            return;
        }

        _isWebSyncing = true;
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
        _isWebSyncing = false;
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
                cb.invoke(false, I18n.str(Rez.Strings.SyncNotJson));
            }
            return;
        }

        var rootDict = data as Dictionary;
        var lic = rootDict.get("license");
        if (lic instanceof Dictionary) {
            LicenseService.applyServerLicense(lic as Dictionary);
        }

        var parsed = parseScheduleDict(rootDict);
        if (parsed == null) {
            if (cb != null) {
                cb.invoke(false, I18n.str(Rez.Strings.SyncBadSchema));
            }
            return;
        }

        saveBundleSharded(parsed, "web");
        _bundle = parsed;

        var count = parsed.dayOrder.size();
        if (cb != null) {
            cb.invoke(true, I18n.str(Rez.Strings.SyncOkPrefix) + count.format("%d") + ")");
        }
    }

    private function formatCommError(code as Number) as String {
        if (code == Communications.BLE_CONNECTION_UNAVAILABLE || code == -104) {
            return I18n.str(Rez.Strings.SyncErrNoPhone);
        } else if (code == Communications.NETWORK_REQUEST_TIMED_OUT || code == -300) {
            return I18n.str(Rez.Strings.SyncErrTimeout);
        } else if (code == Communications.INVALID_HTTP_BODY_IN_NETWORK_RESPONSE || code == -400) {
            return I18n.str(Rez.Strings.SyncErrBadJson);
        } else if (code == Communications.NETWORK_RESPONSE_TOO_LARGE || code == -402 || code == Communications.NETWORK_RESPONSE_OUT_OF_MEMORY || code == -403) {
            return I18n.str(Rez.Strings.SyncErrTooLarge);
        }
        return "HTTP " + code.format("%d");
    }

    // =========================================================================
    // SCHEMA PARSERS (Supports both v2 workouts[] and legacy v1 days{})
    // =========================================================================

    private function parseScheduleDict(root as Dictionary) as WorkoutModels.ScheduleBundle? {
        var hasWorkouts = root.hasKey("workouts");
        var hasDays = root.hasKey("days");
        if (!hasWorkouts && !hasDays) {
            return null;
        }

        var bundle = new WorkoutModels.ScheduleBundle();
        bundle.goal = WorkoutModels.parseStr(root, "goal", "fat_loss");
        bundle.defaultRestSec = WorkoutModels.parseNum(root, "defaultRestSec", 90);
        bundle.transitionRestSec = WorkoutModels.parseNum(root, "transitionRestSec", 120);
        bundle.warmupSec = WorkoutModels.parseNum(root, "warmupSec", 0);
        bundle.cooldownSec = WorkoutModels.parseNum(root, "cooldownSec", 0);

        if (root.hasKey("catalog")) {
            var rawCatalog = root.get("catalog");
            if (rawCatalog instanceof Array) {
                parseCatalogArray(rawCatalog as Array, bundle);
            }
        }

        if (hasWorkouts) {
            var rawWorkouts = root.get("workouts");
            if (rawWorkouts instanceof Array) {
                var arr = rawWorkouts as Array;
                for (var w = 0; w < arr.size(); w++) {
                    var item = arr[w];
                    if (item instanceof Dictionary) {
                        var plan = parseSinglePlan(item as Dictionary, bundle, false);
                        if (plan != null) {
                            bundle.days.put(plan.dayKey, plan);
                            bundle.dayOrder.add(plan.dayKey);
                        }
                    }
                }
            }
        } else if (hasDays) {
            // Backwards compatibility with legacy v1 days ("1".."7")
            var rawDays = root.get("days");
            if (rawDays instanceof Dictionary) {
                var daysDict = rawDays as Dictionary;
                var orderedKeys = ["1", "2", "3", "4", "5", "6", "7"] as Array<String>;
                for (var d = 0; d < orderedKeys.size(); d++) {
                    var key = orderedKeys[d];
                    if (daysDict.hasKey(key)) {
                        var dayObj = daysDict.get(key);
                        if (dayObj instanceof Dictionary) {
                            var dayCopy = dayObj as Dictionary;
                            if (!dayCopy.hasKey("id")) {
                                dayCopy.put("id", key);
                            }
                            var legacyPlan = parseSinglePlan(dayCopy, bundle, false);
                            if (legacyPlan != null) {
                                bundle.days.put(legacyPlan.dayKey, legacyPlan);
                                bundle.dayOrder.add(legacyPlan.dayKey);
                            }
                        }
                    }
                }
            }
        }

        if (bundle.dayOrder.size() == 0 && bundle.catalog.size() == 0) {
            return null;
        }
        return bundle;
    }

    private function parseCatalogArray(rawCatalog as Array, bundle as WorkoutModels.ScheduleBundle) as Void {
        var catLen = rawCatalog.size();
        for (var i = 0; i < catLen; i++) {
            var item = rawCatalog[i];
            if (item instanceof Dictionary) {
                var d = item as Dictionary;
                var id = WorkoutModels.parseStr(d, "id", "");
                if (id.length() > 0) {
                    var name = WorkoutModels.parseStr(d, "name", id);
                    var grp = WorkoutModels.parseStr(d, "group", "Gym");
                    var w = WorkoutModels.parseFloat(d, "weight", 0.0f);
                    var uni = WorkoutModels.parseBoolAlias(d, "uni", "unilateral", false);
                    var bw = WorkoutModels.parseBoolAlias(d, "bw", "bodyweight", false);
                    var tm = WorkoutModels.parseBool(d, "timed", false);
                    var tSec = WorkoutModels.parseNum(d, "targetSec", tm ? 45 : 0);
                    var m = new WorkoutModels.MachineDef(id, name, grp, w, uni, bw, tm, tSec);
                    bundle.catalog.add(m);
                    bundle.catalogById.put(id, m);
                }
            }
        }
    }

    private function parseSinglePlan(
        planDict as Dictionary,
        bundle as WorkoutModels.ScheduleBundle,
        restoreProgress as Boolean
    ) as WorkoutModels.DayPlan? {
        var planId = WorkoutModels.parseStr(planDict, "id", "w_" + bundle.dayOrder.size().format("%d"));
        var title = WorkoutModels.parseStr(planDict, "title", planId);
        var warmup = WorkoutModels.parseNum(planDict, "warmupSec", bundle.warmupSec);
        var cooldown = WorkoutModels.parseNum(planDict, "cooldownSec", bundle.cooldownSec);
        var trans = WorkoutModels.parseNum(planDict, "transitionRestSec", bundle.transitionRestSec);
        var exArray = [] as Array<WorkoutModels.PlannedExercise>;

        var rawExList = planDict.get("exercises");
        if (rawExList instanceof Array) {
            var arr = rawExList as Array;
            for (var j = 0; j < arr.size(); j++) {
                var exObj = arr[j];
                if (exObj instanceof Dictionary) {
                    var exDict = exObj as Dictionary;
                    var exId = WorkoutModels.parseStr(exDict, "id", "ex_" + j.format("%d"));
                    var catEntry = bundle.catalogById.get(exId);

                    var defName = (catEntry != null) ? catEntry.name : exId;
                    var defGrp = (catEntry != null) ? catEntry.group : "Gym";
                    var defW = (catEntry != null) ? catEntry.defaultWeight : 0.0f;
                    var defUni = (catEntry != null) ? catEntry.unilateral : false;
                    var defBw = (catEntry != null) ? catEntry.bodyweight : false;
                    var defTm = (catEntry != null) ? catEntry.timed : false;
                    var defTSec = (catEntry != null) ? catEntry.targetSec : 0;

                    var exName = WorkoutModels.parseStr(exDict, "name", defName);
                    var exGrp = WorkoutModels.parseStr(exDict, "group", defGrp);
                    var sets = WorkoutModels.parseNum(exDict, "sets", 3);
                    var warmupSets = WorkoutModels.parseNum(exDict, "warmupSets", 0);
                    var reps = WorkoutModels.parseNumAlias(exDict, "reps", "targetReps", 12);
                    var weight = WorkoutModels.parseFloat(exDict, "weight", defW);
                    var rest = WorkoutModels.parseNum(exDict, "restSec", bundle.defaultRestSec);
                    var uni = WorkoutModels.parseBoolAlias(exDict, "uni", "unilateral", defUni);
                    var bw = WorkoutModels.parseBoolAlias(exDict, "bw", "bodyweight", defBw);
                    var tm = WorkoutModels.parseBool(exDict, "timed", defTm);
                    var tSec = WorkoutModels.parseNum(exDict, "targetSec", defTSec);
                    var ss = WorkoutModels.parseStrAlias(exDict, "ss", "supersetId", "");

                    var ex = new WorkoutModels.PlannedExercise(
                        exId, exName, exGrp, sets, warmupSets, reps, weight, rest, uni, bw, tm, tSec, ss
                    );
                    if (restoreProgress) {
                        ex.plannedWeightKg = WorkoutModels.parseFloat(exDict, "pw", weight);
                        ex.completedSets = WorkoutModels.parseNum(exDict, "cs", 0);
                        ex.completedWarmupSets = WorkoutModels.parseNum(exDict, "cw", 0);
                        ex.isDone = WorkoutModels.parseBool(exDict, "dn", false);
                    }
                    exArray.add(ex);
                }
            }
        }

        if (exArray.size() == 0) {
            return null;
        }
        return new WorkoutModels.DayPlan(planId, title, warmup, cooldown, trans, exArray);
    }
}