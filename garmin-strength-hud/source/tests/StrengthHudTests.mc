import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

(:test)
module StrengthHudTests {

    var _capturedBle as Array<Dictionary> = [] as Array<Dictionary>;

    function onCaptureBle(payload as Dictionary) as Void {
        _capturedBle.add(payload);
    }

    function makeBleSink() as Method(payload as Dictionary) as Void {
        return new Lang.Method(StrengthHudTests, :onCaptureBle) as Method(payload as Dictionary) as Void;
    }

    function resetStorageAndPrefs() as Void {
        Application.Storage.clearValues();
        I18n.setWeightUnitPref(1); // Deterministic metric default for tests
        _capturedBle = [] as Array<Dictionary>;
    }

    function approxEq(a as Float, b as Float, eps as Float) as Boolean {
        var diff = a - b;
        if (diff < 0.0f) {
            diff = -diff;
        }
        return (diff <= eps);
    }

    // -------------------------------------------------------------------------
    // 1. I18n & kg/lb conversion / rounding stability
    // -------------------------------------------------------------------------
    (:test)
    function testI18nWeightConversionAndRounding(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();

        // Metric formatting & stepping
        I18n.setWeightUnitPref(1);
        Test.assert(!I18n.isImperial());
        Test.assertEqual("kg", I18n.getUnitCode());
        Test.assertEqual("50 kg", I18n.formatWeight(50.0f, false));
        Test.assertEqual("17.5 kg", I18n.formatWeight(17.5f, false));
        Test.assertEqual("-- kg", I18n.formatWeight(0.0f, false));

        var wKg = I18n.adjustWeightKgByDisplayDelta(20.0f, 2.5f);
        Test.assert(approxEq(wKg, 22.5f, 0.01f));
        wKg = I18n.adjustWeightKgByDisplayDelta(wKg, -2.5f);
        Test.assert(approxEq(wKg, 20.0f, 0.01f));
        // Floor clamp at 0
        Test.assert(approxEq(I18n.adjustWeightKgByDisplayDelta(2.0f, -10.0f), 0.0f, 0.01f));

        // Imperial formatting & zero-drift stepping (45 lb -> +5 -> 50 lb -> -5 -> 45 lb)
        I18n.setWeightUnitPref(2);
        Test.assert(I18n.isImperial());
        Test.assertEqual("lb", I18n.getUnitCode());

        var base45LbInKg = 45.0f / I18n.KG_TO_LB;
        Test.assert(approxEq(I18n.kgToDisplay(base45LbInKg), 45.0f, 0.01f));
        Test.assertEqual("45 lb", I18n.formatWeight(base45LbInKg, false));

        var stepUpKg = I18n.adjustWeightKgByDisplayDelta(base45LbInKg, 5.0f);
        Test.assertEqual("50 lb", I18n.formatWeight(stepUpKg, false));
        var stepBackKg = I18n.adjustWeightKgByDisplayDelta(stepUpKg, -5.0f);
        Test.assertEqual("45 lb", I18n.formatWeight(stepBackKg, false));

        var halfStepKg = I18n.adjustWeightKgByDisplayDelta(stepBackKg, 2.5f);
        Test.assertEqual("47.5 lb", I18n.formatWeight(halfStepKg, false));

        // Bodyweight overrides weight value
        var bwStr = I18n.formatWeight(80.0f, true);
        Test.assert(bwStr.length() > 0 && !bwStr.equals("80 lb"));

        resetStorageAndPrefs();
        logger.debug("I18n kg/lb conversion & rounding OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 2. WorkoutModels safe parsers, formatDuration, hashExerciseId
    // -------------------------------------------------------------------------
    (:test)
    function testWorkoutModelsParsersAndDuration(logger as Test.Logger) as Boolean {
        var sample = {
            "s" => "Bench",
            "n" => 12,
            "f" => 22.5f,
            "bTrue" => true,
            "bNum" => 1,
            "targetReps" => 15,
            "unilateral" => true,
            "supersetId" => "B"
        };

        Test.assertEqual("Bench", WorkoutModels.parseStr(sample, "s", "fallback"));
        Test.assertEqual("fallback", WorkoutModels.parseStr(sample, "missing", "fallback"));
        Test.assertEqual(12, WorkoutModels.parseNum(sample, "n", 0));
        Test.assertEqual(22, WorkoutModels.parseNum(sample, "f", 0));
        Test.assert(approxEq(WorkoutModels.parseFloat(sample, "f", 0.0f), 22.5f, 0.01f));
        Test.assert(approxEq(WorkoutModels.parseFloat(sample, "n", 0.0f), 12.0f, 0.01f));
        Test.assert(WorkoutModels.parseBool(sample, "bTrue", false));
        Test.assert(WorkoutModels.parseBool(sample, "bNum", false));

        // Alias resolution (v2 compact key vs v1 verbose key)
        Test.assertEqual(15, WorkoutModels.parseNumAlias(sample, "reps", "targetReps", 8));
        Test.assert(WorkoutModels.parseBoolAlias(sample, "uni", "unilateral", false));
        Test.assertEqual("B", WorkoutModels.parseStrAlias(sample, "ss", "supersetId", ""));

        // Duration formatting
        Test.assertEqual("00:00", WorkoutModels.formatDuration(0));
        Test.assertEqual("01:30", WorkoutModels.formatDuration(90));
        Test.assertEqual("1:01:01", WorkoutModels.formatDuration(3661));
        Test.assertEqual("-00:15", WorkoutModels.formatDuration(-15));

        // Deterministic positive 31-bit hash
        var h1 = WorkoutModels.hashExerciseId("bench_press");
        var h2 = WorkoutModels.hashExerciseId("bench_press");
        var h3 = WorkoutModels.hashExerciseId("squat");
        Test.assert(h1 >= 0);
        Test.assertEqual(h1, h2);
        Test.assert(h1 != h3);

        logger.debug("WorkoutModels parsers & helpers OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 3. PlannedExercise warmup/superset/timed helpers & CompletedSet volume
    // -------------------------------------------------------------------------
    (:test)
    function testPlannedExerciseAndVolumeRules(logger as Test.Logger) as Boolean {
        var ex = new WorkoutModels.PlannedExercise(
            "bench_press", "Bench Press", "Chest",
            4, 2, 10, 80.0f, 90, false, false, false, 0, "A"
        );

        Test.assert(ex.isInWarmupSet());
        Test.assertEqual(6, ex.getTotalPlannedSets());
        Test.assertEqual(0, ex.getTotalCompletedSets());
        Test.assert(ex.hasSuperset());

        ex.completedWarmupSets = 2;
        Test.assert(!ex.isInWarmupSet());
        ex.completedSets = 1;
        Test.assertEqual(3, ex.getTotalCompletedSets());

        var planDict = ex.toPlanDict();
        Test.assertEqual("bench_press", WorkoutModels.parseStr(planDict, "id", ""));
        Test.assertEqual(2, WorkoutModels.parseNum(planDict, "warmupSets", 0));
        Test.assertEqual("A", WorkoutModels.parseStr(planDict, "ss", ""));

        var cpDict = ex.toCheckpointDict();
        Test.assertEqual(2, WorkoutModels.parseNum(cpDict, "cw", 0));
        Test.assertEqual(1, WorkoutModels.parseNum(cpDict, "cs", 0));

        // Volume rules: working = weight * reps; warmup / bodyweight / timed = 0
        var workSet = new WorkoutModels.CompletedSet(0, "bench_press", "Bench", 1, 10, 80.0f, 35, 90, false, false, false);
        var wuSet = new WorkoutModels.CompletedSet(0, "bench_press", "Bench", 1, 10, 40.0f, 25, 60, false, true, false);
        var bwSet = new WorkoutModels.CompletedSet(1, "pullups", "Pull-Ups", 1, 12, 0.0f, 30, 90, true, false, false);
        var timedSet = new WorkoutModels.CompletedSet(2, "plank", "Plank", 1, 1, 10.0f, 60, 60, false, false, true);

        Test.assert(approxEq(workSet.getVolume(), 800.0f, 0.01f));
        Test.assert(approxEq(wuSet.getVolume(), 0.0f, 0.01f));
        Test.assert(approxEq(bwSet.getVolume(), 0.0f, 0.01f));
        Test.assert(approxEq(timedSet.getVolume(), 0.0f, 0.01f));

        logger.debug("PlannedExercise & volume rules OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 4. DefaultSchedule integrity (4 universal templates + 30 catalog items)
    // -------------------------------------------------------------------------
    (:test)
    function testDefaultScheduleIntegrity(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();
        var bundle = sync.getBundle();

        Test.assertEqual(4, bundle.dayOrder.size());
        Test.assertEqual(30, bundle.catalog.size());

        var foundTimed = false;
        var foundUnilateral = false;
        var foundWarmup = false;
        var foundSuperset = false;

        for (var i = 0; i < bundle.dayOrder.size(); i++) {
            var key = bundle.dayOrder[i];
            var plan = bundle.days.get(key);
            Test.assert(plan != null);
            var p = plan as WorkoutModels.DayPlan;
            Test.assert(p.exercises.size() >= 4);
            for (var j = 0; j < p.exercises.size(); j++) {
                var e = p.exercises[j];
                Test.assert(bundle.catalogById.hasKey(e.id));
                Test.assert(e.targetSets > 0);
                if (e.timed) {
                    foundTimed = true;
                    Test.assert(e.targetSec >= 30);
                }
                if (e.unilateral) { foundUnilateral = true; }
                if (e.warmupSets > 0) { foundWarmup = true; }
                if (e.hasSuperset()) { foundSuperset = true; }
            }
        }

        Test.assert(foundTimed);
        Test.assert(foundUnilateral);
        Test.assert(foundWarmup);
        Test.assert(foundSuperset);

        logger.debug("DefaultSchedule integrity OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 5. SyncService v2 JSON + legacy v1 JSON backwards compatibility + errors
    // -------------------------------------------------------------------------
    (:test)
    function testSyncServiceV2AndLegacyV1Json(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();

        // v2 payload
        var v2Payload = {
            "version" => 2,
            "defaultRestSec" => 75,
            "transitionRestSec" => 60,
            "catalog" => [
                { "id" => "squat", "name" => "Squat", "group" => "Legs", "weight" => 80.0f }
            ],
            "workouts" => [
                {
                    "id" => "custom_leg",
                    "title" => "Custom Legs",
                    "warmupSec" => 180,
                    "cooldownSec" => 0,
                    "exercises" => [
                        { "id" => "squat", "sets" => 5, "warmupSets" => 2, "reps" => 5, "weight" => 85.0f, "restSec" => 120 }
                    ]
                }
            ]
        };
        sync.onSyncResponse(200, v2Payload);

        // Reload in a brand-new SyncService to confirm sharded Storage persistence
        var syncReloaded = new SyncService();
        var bundle = syncReloaded.getBundle();
        Test.assertEqual(1, bundle.dayOrder.size());
        Test.assertEqual("custom_leg", bundle.dayOrder[0]);
        var plan = bundle.days.get("custom_leg");
        Test.assert(plan != null);
        var p = plan as WorkoutModels.DayPlan;
        Test.assertEqual("Custom Legs", p.title);
        Test.assertEqual(2, p.exercises[0].warmupSets);
        Test.assertEqual(5, p.exercises[0].targetSets);

        // Legacy v1 payload ("days": {"1": ...})
        var v1Payload = {
            "version" => 1,
            "defaultRestSec" => 90,
            "catalog" => [
                { "id" => "curl", "name" => "Biceps Curl", "group" => "Arms", "weight" => 15.0f }
            ],
            "days" => {
                "1" => {
                    "title" => "Legacy Day 1",
                    "exercises" => [
                        { "id" => "curl", "sets" => 3, "targetReps" => 12, "unilateral" => true }
                    ]
                }
            }
        };
        syncReloaded.onSyncResponse(200, v1Payload);
        var bLegacy = syncReloaded.getBundle();
        Test.assertEqual(1, bLegacy.dayOrder.size());
        var pLegacy = bLegacy.days.get("1");
        Test.assert(pLegacy != null);
        Test.assertEqual("Legacy Day 1", (pLegacy as WorkoutModels.DayPlan).title);
        Test.assert((pLegacy as WorkoutModels.DayPlan).exercises[0].unilateral);

        // Bad HTTP & schema responses must NOT overwrite existing valid bundle
        syncReloaded.onSyncResponse(-402, null);
        syncReloaded.onSyncResponse(200, "not a dict");
        syncReloaded.onSyncResponse(200, { "foo" => "bar" });
        Test.assertEqual(1, syncReloaded.getBundle().dayOrder.size());

        resetStorageAndPrefs();
        logger.debug("SyncService v2 & legacy v1 JSON OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 6. BLE Protocol v2 chunked sync, unitPref sync, & stale plan cleanup
    // -------------------------------------------------------------------------
    (:test)
    function testBleProtocolV2ChunkedSyncAndCleanup(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();
        sync.setBleTestSink(makeBleSink());

        // Ping -> Pong wire contract check
        sync.processIncomingBleData({ "v" => 2, "type" => "ping", "ts" => 1700000000 });
        Test.assertEqual(1, _capturedBle.size());
        Test.assertEqual("pong", WorkoutModels.parseStr(_capturedBle[0], "type", ""));
        Test.assertEqual(2, WorkoutModels.parseNum(_capturedBle[0], "v", 0));
        _capturedBle = [] as Array<Dictionary>;

        // Begin BLE sync #1 with 2 plans + 1 catalog chunk + unitPref=lb
        sync.processIncomingBleData({
            "v" => 2,
            "type" => "sync_begin",
            "syncId" => "s_100",
            "seq" => 0,
            "planCount" => 2,
            "catChunks" => 1,
            "defaultRestSec" => 90,
            "transitionRestSec" => 60,
            "unitPref" => "lb"
        });
        Test.assert(sync.isBleSyncInProgress());
        Test.assert(I18n.isImperial());

        // Mismatched syncId must be rejected with ok=false ACK and not saved
        sync.processIncomingBleData({
            "v" => 2,
            "type" => "sync_plan",
            "syncId" => "wrong_id",
            "seq" => 1,
            "plan" => { "id" => "bad_plan", "title" => "Bad", "exercises" => [] }
        });
        Test.assert(Application.Storage.getValue(sync.STORAGE_KEY_PLAN_PREFIX + "bad_plan") == null);
        Test.assertEqual(2, _capturedBle.size());
        Test.assert(WorkoutModels.parseBool(_capturedBle[0], "ok", false));
        Test.assert(!WorkoutModels.parseBool(_capturedBle[1], "ok", true));

        // Send 2 valid plans
        sync.processIncomingBleData({
            "v" => 2,
            "type" => "sync_plan",
            "syncId" => "s_100",
            "seq" => 1,
            "plan" => {
                "id" => "ble_p1",
                "title" => "BLE Push",
                "exercises" => [
                    { "id" => "bp", "name" => "Bench", "sets" => 4, "reps" => 8, "weight" => 70.0f }
                ]
            }
        });
        sync.processIncomingBleData({
            "v" => 2,
            "type" => "sync_plan",
            "syncId" => "s_100",
            "seq" => 2,
            "plan" => {
                "id" => "ble_p2",
                "title" => "BLE Pull",
                "exercises" => [
                    { "id" => "row", "name" => "Row", "sets" => 3, "reps" => 12, "weight" => 50.0f }
                ]
            }
        });
        sync.processIncomingBleData({
            "v" => 2,
            "type" => "sync_catalog",
            "syncId" => "s_100",
            "seq" => 3,
            "chunkIdx" => 0,
            "items" => [
                { "id" => "bp", "name" => "Bench", "group" => "Chest", "weight" => 70.0f }
            ]
        });
        sync.processIncomingBleData({
            "v" => 2,
            "type" => "sync_end",
            "syncId" => "s_100",
            "seq" => 4,
            "planIds" => ["ble_p1", "ble_p2"]
        });

        Test.assert(!sync.isBleSyncInProgress());
        Test.assertEqual(2, sync.getBundle().dayOrder.size());
        Test.assert(sync.getBundle().days.hasKey("ble_p1"));
        Test.assert(sync.getBundle().days.hasKey("ble_p2"));

        // BLE sync #2 drops ble_p2 -> verify stale key plan_ble_p2 is deleted!
        sync.processIncomingBleData({
            "v" => 2, "type" => "sync_begin", "syncId" => "s_200", "seq" => 0, "catChunks" => 1
        });
        sync.processIncomingBleData({
            "v" => 2, "type" => "sync_plan", "syncId" => "s_200", "seq" => 1,
            "plan" => {
                "id" => "ble_p1",
                "title" => "BLE Push v2",
                "exercises" => [
                    { "id" => "bp", "name" => "Bench", "sets" => 5, "reps" => 5, "weight" => 80.0f }
                ]
            }
        });
        sync.processIncomingBleData({
            "v" => 2, "type" => "sync_end", "syncId" => "s_200", "seq" => 2, "planIds" => ["ble_p1"]
        });

        Test.assertEqual(1, sync.getBundle().dayOrder.size());
        Test.assert(Application.Storage.getValue(sync.STORAGE_KEY_PLAN_PREFIX + "ble_p2") == null);
        var p1 = sync.getBundle().days.get("ble_p1") as WorkoutModels.DayPlan;
        Test.assertEqual("BLE Push v2", p1.title);

        resetStorageAndPrefs();
        logger.debug("BLE Protocol v2 chunked sync & cleanup OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 7. Working weight memory & savePlanLocally
    // -------------------------------------------------------------------------
    (:test)
    function testWorkingWeightAndLocalTemplateSave(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();

        sync.saveWorkingWeight("bench_press", 77.5f);
        Test.assert(approxEq(sync.getSavedWeight("bench_press", 60.0f), 77.5f, 0.01f));

        var session = sync.createSessionPlan("push_day");
        Test.assert(approxEq(session.exercises[0].weightKg, 77.5f, 0.01f));

        // Modify plan and save locally as template
        session.exercises[0].targetSets = 6;
        sync.savePlanLocally(session);

        var syncFresh = new SyncService();
        var reloaded = syncFresh.getBundle().days.get("push_day") as WorkoutModels.DayPlan;
        Test.assertEqual(6, reloaded.exercises[0].targetSets);

        resetStorageAndPrefs();
        logger.debug("Working weight & local template save OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 8. Offline workout log queue (FIFO max 5) + log_ack removal
    // -------------------------------------------------------------------------
    (:test)
    function testOfflineWorkoutLogQueueAndAck(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();
        sync.setBleTestSink(makeBleSink());
        var plan = sync.createSessionPlan("full_body");
        var sets = [
            new WorkoutModels.CompletedSet(0, "leg_press", "Leg Press", 1, 12, 100.0f, 35, 90, false, false, false)
        ] as Array<WorkoutModels.CompletedSet>;

        // Enqueue 6 logs; queue cap is 5 so oldest should be evicted cleanly
        for (var i = 0; i < 6; i++) {
            sync.enqueueWorkoutLog(plan, 1700000000 + i, 1800, sets, 12, 1200.0f);
        }
        Test.assertEqual(5, sync.getPendingLogCount());
        Test.assert(_capturedBle.size() > 0);
        Test.assertEqual("workout_log", WorkoutModels.parseStr(_capturedBle[0], "type", ""));

        // Fetch the stored pending ID and acknowledge it via BLE log_ack
        var rawIds = Application.Storage.getValue(sync.STORAGE_KEY_PENDING_LOGS) as Array;
        var firstId = rawIds[0] as String;
        sync.processIncomingBleData({
            "v" => 2,
            "type" => "log_ack",
            "logId" => firstId
        });
        Test.assertEqual(4, sync.getPendingLogCount());
        Test.assert(Application.Storage.getValue(sync.STORAGE_KEY_LOG_PREFIX + firstId) == null);

        resetStorageAndPrefs();
        logger.debug("Offline workout log queue & ACK OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 9. Crash recovery checkpoint save/load/parse/clear
    // -------------------------------------------------------------------------
    (:test)
    function testCrashRecoveryCheckpointRoundtrip(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();
        Test.assert(!sync.hasCheckpoint());

        var plan = sync.createSessionPlan("push_day");
        plan.exercises[0].completedWarmupSets = 1;
        plan.exercises[0].completedSets = 2;
        var sets = [
            new WorkoutModels.CompletedSet(0, "bench_press", "Bench Press", 1, 10, 40.0f, 25, 60, false, true, false),
            new WorkoutModels.CompletedSet(0, "bench_press", "Bench Press", 1, 8, 60.0f, 32, 90, false, false, false)
        ] as Array<WorkoutModels.CompletedSet>;

        sync.saveCheckpoint(plan, 1700000000, 540, 0, WorkoutModels.STATE_REST, 32, 90, sets);
        Test.assert(sync.hasCheckpoint());

        var cp = sync.loadCheckpoint();
        Test.assert(cp != null);
        var cpDict = cp as Dictionary;
        Test.assertEqual(540, WorkoutModels.parseNum(cpDict, "totalSec", 0));

        var parsedPlan = sync.parseCheckpointPlan(cpDict.get("plan") as Dictionary);
        Test.assert(parsedPlan != null);
        var pp = parsedPlan as WorkoutModels.DayPlan;
        Test.assertEqual(1, pp.exercises[0].completedWarmupSets);
        Test.assertEqual(2, pp.exercises[0].completedSets);

        var parsedSets = sync.parseCheckpointSets(cpDict.get("sets") as Array);
        Test.assertEqual(2, parsedSets.size());
        Test.assert(parsedSets[0].isWarmup);
        Test.assert(!parsedSets[1].isWarmup);

        sync.clearCheckpoint();
        Test.assert(!sync.hasCheckpoint());

        logger.debug("Crash recovery checkpoint roundtrip OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 10. RepCounter 25 Hz accelerometer peak detection & debounce
    // -------------------------------------------------------------------------
    (:test)
    function testRepCounterAccelerometerDsp(logger as Test.Logger) as Boolean {
        var rc = new RepCounter(true, null);
        rc.startSet();

        // Helper arrays for 1 second (25 samples) of flat gravity (1000 mg)
        var flatX = [] as Array<Number>;
        var flatY = [] as Array<Number>;
        var flatZ = [] as Array<Number>;
        for (var i = 0; i < 25; i++) {
            flatX.add(0);
            flatY.add(0);
            flatZ.add(1000);
        }
        var t0 = System.getTimer() + 2000;
        // Prime baseline at t0
        rc.processAccelBatch(flatX, flatY, flatZ, t0);
        Test.assertEqual(0, rc.getReps());

        // Batch with small noise (+120 mg, below PEAK_HIGH_MG=240) -> 0 reps
        var noiseZ = [] as Array<Number>;
        for (var j = 0; j < 25; j++) {
            noiseZ.add((j >= 5 && j <= 10) ? 1120 : 1000);
        }
        rc.processAccelBatch(flatX, flatY, noiseZ, t0 + 1000);
        Test.assertEqual(0, rc.getReps());

        // Batch with a real rep peak (+650 mg sustained then return to baseline)
        var repZ = [] as Array<Number>;
        for (var k = 0; k < 25; k++) {
            if (k >= 2 && k <= 7) {
                repZ.add(1650);
            } else {
                repZ.add(1000);
            }
        }
        rc.processAccelBatch(flatX, flatY, repZ, t0 + 2500);
        Test.assertEqual(1, rc.getReps());

        // Rapid bounce only 300 ms later (< 800 ms cooldown) -> must stay 1
        rc.processAccelBatch(flatX, flatY, repZ, t0 + 2800);
        Test.assertEqual(1, rc.getReps());

        // Second rep 2000 ms later -> should count as rep 2
        rc.processAccelBatch(flatX, flatY, repZ, t0 + 4800);
        Test.assertEqual(2, rc.getReps());

        // Manual adjustment & floor at 0
        rc.adjustReps(3);
        Test.assertEqual(5, rc.getReps());
        rc.adjustReps(-10);
        Test.assertEqual(0, rc.getReps());

        // Disabled mode ignores accel batches
        rc.setEnabled(false);
        rc.processAccelBatch(flatX, flatY, repZ, t0 + 7000);
        Test.assertEqual(0, rc.getReps());
        rc.stopSet();

        logger.debug("RepCounter DSP peak detection OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 11. MainWorkoutView: warmup set -> working weight restore -> undo
    // -------------------------------------------------------------------------
    (:test)
    function testWorkoutEngineWarmupAndWorkingSets(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();
        sync.setBleTestSink(makeBleSink());
        sync.setVoicePromptsEnabled(true);
        var ex = new WorkoutModels.PlannedExercise(
            "bench_press", "Bench", "Chest", 2, 1, 10, 80.0f, 90, false, false, false, 0, ""
        );
        var plan = new WorkoutModels.DayPlan("test_wu", "WU Test", 0, 0, 0, [ex]);
        var view = new MainWorkoutView(plan, sync, null);

        Test.assertEqual(WorkoutModels.STATE_READY, view.getState());
        Test.assert(ex.isInWarmupSet());

        // Lower weight to 40 kg for warmup set
        view.adjustCurrentWeightDisplay(-40.0f);
        Test.assert(approxEq(ex.weightKg, 40.0f, 0.05f));

        // Start & finish warmup set
        view.resetDebounceForTest();
        view.onPrimaryAction(); // READY -> ACTIVE_SET (warmup)
        Test.assertEqual(WorkoutModels.STATE_ACTIVE_SET, view.getState());

        view.resetDebounceForTest();
        view.onPrimaryAction(); // ACTIVE_SET -> REST (warmup done)
        Test.assertEqual(WorkoutModels.STATE_REST, view.getState());
        Test.assertEqual(1, ex.completedWarmupSets);
        Test.assertEqual(0, ex.completedSets);
        // Warmup volume must be 0, and working weight must auto-restore back to 80 kg!
        Test.assert(approxEq(view.getTotalVolumeKg(), 0.0f, 0.01f));
        Test.assert(approxEq(ex.weightKg, 80.0f, 0.05f));

        // Start & finish Working Set 1 (auto-fills targetReps=10 -> volume = 800 kg)
        view.resetDebounceForTest();
        view.onPrimaryAction(); // REST -> ACTIVE_SET (working 1)
        Test.assertEqual(WorkoutModels.STATE_ACTIVE_SET, view.getState());

        // Test accidental-start rollback back to Rest
        Test.assert(view.cancelToPreviousRest());
        Test.assertEqual(WorkoutModels.STATE_REST, view.getState());

        // Now actually start & finish Working Set 1
        view.resetDebounceForTest();
        view.onPrimaryAction(); // REST -> ACTIVE_SET
        view.resetDebounceForTest();
        view.onPrimaryAction(); // ACTIVE_SET -> REST
        Test.assertEqual(1, ex.completedSets);
        Test.assert(approxEq(view.getTotalVolumeKg(), 800.0f, 0.1f));

        // Undo last working set -> volume returns to 0
        Test.assert(view.deleteLastSet());
        Test.assertEqual(0, ex.completedSets);
        Test.assert(approxEq(view.getTotalVolumeKg(), 0.0f, 0.01f));

        view.finalizeDiscard();
        resetStorageAndPrefs();
        logger.debug("WorkoutEngine warmup/working/rollback OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 12. MainWorkoutView: Superset alternation + Timed set + Save log enqueue
    // -------------------------------------------------------------------------
    (:test)
    function testWorkoutEngineSupersetsAndTimedSets(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();
        sync.setBleTestSink(makeBleSink());
        sync.setVoicePromptsEnabled(true);
        var exA = new WorkoutModels.PlannedExercise(
            "lat_raise", "Lateral Raise", "Shoulders", 2, 0, 15, 8.0f, 60, false, false, false, 0, "A"
        );
        var exB = new WorkoutModels.PlannedExercise(
            "plank", "Plank", "Core", 2, 0, 1, 0.0f, 60, false, true, true, 45, "A"
        );
        var plan = new WorkoutModels.DayPlan("test_ss", "SS Test", 0, 0, 0, [exA, exB]);
        var view = new MainWorkoutView(plan, sync, null);

        // Start & finish Ex A Set 1 -> should jump directly to Ex B (index 1) in STATE_READY!
        Test.assertEqual(0, view.getCurrentExerciseIndex());
        view.resetDebounceForTest();
        view.onPrimaryAction(); // A Set 1 start
        view.resetDebounceForTest();
        view.onPrimaryAction(); // A Set 1 finish -> Superset jumps to B!
        Test.assertEqual(1, view.getCurrentExerciseIndex());
        Test.assertEqual(WorkoutModels.STATE_READY, view.getState());

        // Start & finish Ex B (Timed) Set 1 -> end of superset round -> STATE_REST
        view.resetDebounceForTest();
        view.onPrimaryAction(); // B Set 1 start (timed)
        Test.assertEqual(WorkoutModels.STATE_ACTIVE_SET, view.getState());
        view.resetDebounceForTest();
        view.onPrimaryAction(); // B Set 1 finish -> STATE_REST
        Test.assertEqual(WorkoutModels.STATE_REST, view.getState());

        // Press START after rest -> should automatically jump back to Ex A (index 0) for Set 2!
        view.resetDebounceForTest();
        view.onPrimaryAction();
        Test.assertEqual(0, view.getCurrentExerciseIndex());
        Test.assertEqual(WorkoutModels.STATE_ACTIVE_SET, view.getState());

        // Save session -> clears checkpoint and enqueues offline workout_log + emits voice_event!
        view.finalizeSave();
        Test.assert(!sync.hasCheckpoint());
        Test.assertEqual(1, sync.getPendingLogCount());

        var sawSupersetVoice = false;
        var sawWorkoutLog = false;
        for (var m = 0; m < _capturedBle.size(); m++) {
            var msgType = WorkoutModels.parseStr(_capturedBle[m], "type", "");
            if (msgType.equals("voice_event") && WorkoutModels.parseStr(_capturedBle[m], "event", "").equals("superset_next")) {
                sawSupersetVoice = true;
            } else if (msgType.equals("workout_log")) {
                sawWorkoutLog = true;
            }
        }
        Test.assert(sawSupersetVoice);
        Test.assert(sawWorkoutLog);

        resetStorageAndPrefs();
        logger.debug("WorkoutEngine supersets & timed sets OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 13. LicenseService (Built-in free forever, 3 custom trials, server Pro) & pong.watchId
    // -------------------------------------------------------------------------
    (:test)
    function testLicenseServiceTrialAndWatchIdPong(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        LicenseService.resetForTest();

        // Hardware watchId must be non-empty & deterministic
        var wid1 = LicenseService.getWatchId();
        var wid2 = LicenseService.getWatchId();
        Test.assert(wid1.length() >= 8);
        Test.assertEqual(wid1, wid2);

        // Built-in plans & Free Gym are always free and do not consume trial
        Test.assert(!LicenseService.isPro());
        Test.assertEqual(LicenseService.FREE_TRIAL_CUSTOM_RUNS, LicenseService.getTrialRemaining());
        Test.assert(LicenseService.canStartPlan("full_body"));
        Test.assert(LicenseService.canStartPlan("free"));
        LicenseService.recordPlanStarted("full_body");
        Test.assertEqual(LicenseService.FREE_TRIAL_CUSTOM_RUNS, LicenseService.getTrialRemaining());

        // Custom plan consumes 3 free trial sessions, then blocks until Pro
        for (var i = 0; i < LicenseService.FREE_TRIAL_CUSTOM_RUNS; i++) {
            Test.assert(LicenseService.canStartPlan("custom_ppl"));
            LicenseService.recordPlanStarted("custom_ppl");
        }
        Test.assertEqual(0, LicenseService.getTrialRemaining());
        if (LicenseService.ENFORCE_TRIAL_GATE) {
            Test.assert(!LicenseService.canStartPlan("custom_ppl"));
        } else {
            Test.assert(LicenseService.canStartPlan("custom_ppl"));
        }
        // Built-in still allowed even after trial ended!
        Test.assert(LicenseService.canStartPlan("push"));

        // Server license response unlocks Pro forever (even via onSyncResponse)
        var sync = new SyncService();
        sync.setBleTestSink(makeBleSink());
        sync.onSyncResponse(200, {
            "version" => 2,
            "license" => { "pro" => true, "plan" => "lifetime" },
            "workouts" => [
                {
                    "id" => "custom_ppl",
                    "title" => "Custom PPL",
                    "exercises" => [
                        { "id" => "bp", "name" => "Bench", "sets" => 3, "reps" => 10, "weight" => 60.0f }
                    ]
                }
            ]
        });
        Test.assert(LicenseService.isPro());
        Test.assert(LicenseService.canStartPlan("custom_ppl"));

        // BLE pong carries watchId & isPro=true
        sync.processIncomingBleData({ "v" => 2, "type" => "ping", "ts" => 1700000001 });
        Test.assertEqual(1, _capturedBle.size());
        Test.assertEqual(wid1, WorkoutModels.parseStr(_capturedBle[0], "watchId", ""));
        Test.assert(WorkoutModels.parseBool(_capturedBle[0], "isPro", false));

        LicenseService.resetForTest();
        resetStorageAndPrefs();
        logger.debug("LicenseService & pong.watchId OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 14. Pure Monkey C QR Code Version 3-L (29x29) structural & capacity test
    // -------------------------------------------------------------------------
    (:test)
    function testQrCodeVersion3LEncoder(logger as Test.Logger) as Boolean {
        var mat = QrCode.encodeVersion3L("https://api.strengthhud.app/p/3Z2MTT");
        Test.assert(mat != null);
        var m = mat as Array<Boolean>;
        Test.assertEqual(29 * 29, m.size());

        // Top-left finder corners (0,0), (0,6), (6,0), (6,6) dark; center (3,3) dark; separator (0,7) light
        Test.assert(m[0]);
        Test.assert(m[6]);
        Test.assert(m[6 * 29 + 0]);
        Test.assert(m[6 * 29 + 6]);
        Test.assert(m[3 * 29 + 3]);
        Test.assert(!m[7]);
        // Top-right finder (0,22) dark; bottom-left finder (22,0) dark
        Test.assert(m[22]);
        Test.assert(m[22 * 29 + 0]);
        // Alignment center (22,22) dark & inner ring (21,22) light
        Test.assert(m[22 * 29 + 22]);
        Test.assert(!m[21 * 29 + 22]);
        // Fixed dark module (21,8)
        Test.assert(m[21 * 29 + 8]);

        // Over-capacity string (> 53 bytes) safely returns null
        Test.assert(QrCode.encodeVersion3L("https://api.strengthhud.app/p/THIS_STRING_IS_WAY_OVER_53_BYTES_LONG") == null);

        logger.debug("QrCode Version 3-L (29x29) OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 15. Single-press pause interruption, Variant A auto-start, & 4s vibrations
    // -------------------------------------------------------------------------
    (:test)
    function testSinglePressPauseVariantAAndVibrations(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();
        sync.setBleTestSink(makeBleSink());
        var ex1 = new WorkoutModels.PlannedExercise(
            "bench_press", "Bench", "Chest", 2, 0, 10, 60.0f, 6, false, false, false, 0, ""
        );
        var ex2 = new WorkoutModels.PlannedExercise(
            "lat_pulldown", "Pulldown", "Back", 2, 0, 12, 50.0f, 6, false, false, false, 0, ""
        );
        var plan = new WorkoutModels.DayPlan("test_p1", "Pause Test", 60, 0, 240, [ex1, ex2]);
        var view = new MainWorkoutView(plan, sync, null);

        // Start of workout (even warmup!) must trigger start vibration
        Test.assertEqual(WorkoutModels.STATE_WARMUP, view.getState());
        Test.assertEqual(1, view.getStartVibeCount());

        // End warmup -> enters 4-min STATE_TRANSITION
        view.resetDebounceForTest();
        view.onPrimaryAction();
        Test.assertEqual(WorkoutModels.STATE_TRANSITION, view.getState());

        // Single-press interrupt of 4-min transition pause must jump STRAIGHT into STATE_ACTIVE_SET!
        view.resetDebounceForTest();
        view.onPrimaryAction();
        Test.assertEqual(WorkoutModels.STATE_ACTIVE_SET, view.getState());
        Test.assertEqual(2, view.getStartVibeCount());

        // Finish Set 1 -> enters STATE_REST (6 sec)
        view.resetDebounceForTest();
        view.onPrimaryAction();
        Test.assertEqual(WorkoutModels.STATE_REST, view.getState());
        Test.assertEqual(0, view.getCountdownVibeCount());

        // Open timeline during rest; tick 1..5s -> countdown ticks at 4, 3, 2, 1s (4 vibes) & closes timeline!
        view.openOrScrollTimeline(0);
        Test.assert(view.isTimelineOpen());
        for (var s = 0; s < 5; s++) {
            view.onTimerTick();
        }
        Test.assertEqual(WorkoutModels.STATE_REST, view.getState());
        Test.assert(!view.isTimelineOpen());
        Test.assertEqual(4, view.getCountdownVibeCount());

        // Tick 6th second (remaining == 0) -> Variant A auto-starts Set 2 with start vibration!
        view.onTimerTick();
        Test.assertEqual(WorkoutModels.STATE_ACTIVE_SET, view.getState());
        Test.assertEqual(3, view.getStartVibeCount());

        view.finalizeDiscard();
        resetStorageAndPrefs();
        logger.debug("Single-press pause, Variant A auto-start, & 4s vibrations OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 16. Motion auto-start detector (grace period, spike rejection, 2s sustain)
    // -------------------------------------------------------------------------
    (:test)
    function testMotionAutoStartDetectorAndEngine(logger as Test.Logger) as Boolean {
        var rc = new RepCounter(true, null);
        rc.startMotionWatch(null);
        Test.assert(rc.isWatchingMotion());

        var flatX = [] as Array<Number>;
        var flatY = [] as Array<Number>;
        var flatZ = [] as Array<Number>;
        var activeZ = [] as Array<Number>;
        var spikeZ = [] as Array<Number>;
        for (var i = 0; i < 25; i++) {
            flatX.add(0);
            flatY.add(0);
            flatZ.add(1000);
            activeZ.add((i >= 4 && i <= 14) ? 1600 : 1000);
            spikeZ.add((i == 10) ? 1500 : 1000);
        }

        var t0 = System.getTimer();
        // Prime baseline during grace period (< 2000 ms) -> must not trigger even with motion
        Test.assert(!rc.processMotionBatch(flatX, flatY, flatZ, t0 + 500));
        Test.assert(!rc.processMotionBatch(flatX, flatY, activeZ, t0 + 1500));

        // After grace period: single spike (< 4 samples) -> rejected
        Test.assert(!rc.processMotionBatch(flatX, flatY, spikeZ, t0 + 3000));

        // First sustained active batch -> streak=1, not triggered yet
        Test.assert(!rc.processMotionBatch(flatX, flatY, activeZ, t0 + 4000));

        // Second consecutive sustained active batch -> triggers true!
        Test.assert(rc.processMotionBatch(flatX, flatY, activeZ, t0 + 5000));
        rc.stopMotionWatch();
        Test.assert(!rc.isWatchingMotion());

        // Engine integration: onMotionAutoStart transitions STATE_READY -> STATE_ACTIVE_SET with backdate
        resetStorageAndPrefs();
        var sync = new SyncService();
        sync.setAutoStartMotionEnabled(true);
        var ex = new WorkoutModels.PlannedExercise(
            "bench_press", "Bench", "Chest", 2, 0, 10, 60.0f, 60, false, false, false, 0, ""
        );
        var plan = new WorkoutModels.DayPlan("test_mot", "Motion Test", 0, 0, 0, [ex]);
        var view = new MainWorkoutView(plan, sync, null);
        Test.assertEqual(WorkoutModels.STATE_READY, view.getState());
        view.onMotionAutoStart(2);
        Test.assertEqual(WorkoutModels.STATE_ACTIVE_SET, view.getState());
        Test.assertEqual(2, view.getPhaseSec());

        view.finalizeDiscard();
        resetStorageAndPrefs();
        logger.debug("Motion auto-start DSP & engine OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 17. Full-day Workout Timeline statuses & UP/DOWN navigation
    // -------------------------------------------------------------------------
    (:test)
    function testFullDayTimelineStatusesAndScroll(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();
        var ex1 = new WorkoutModels.PlannedExercise("ex1", "Ex One", "Chest", 1, 0, 10, 50.0f, 60, false, false, false, 0, "");
        var ex2 = new WorkoutModels.PlannedExercise("ex2", "Ex Two", "Back", 2, 0, 12, 45.0f, 60, false, false, false, 0, "");
        var plan = new WorkoutModels.DayPlan("test_tl", "Timeline Test", 300, 300, 0, [ex1, ex2]);
        var view = new MainWorkoutView(plan, sync, null);

        // During warmup: Warmup=1(current), Ex1=2, Ex2=2, Cooldown=2
        var items0 = view.buildTimelineItems();
        Test.assertEqual(4, items0.size());
        Test.assertEqual(1, WorkoutModels.parseNum(items0[0], "status", -1));
        Test.assertEqual(2, WorkoutModels.parseNum(items0[1], "status", -1));

        // Finish warmup -> active Ex1; finish Ex1 (1 set) -> moves to Ex2
        view.resetDebounceForTest();
        view.onPrimaryAction(); // Warmup -> Active Ex1 (transitionRestSec==0)
        view.resetDebounceForTest();
        view.onPrimaryAction(); // Finish Ex1 -> Ready Ex2

        var items1 = view.buildTimelineItems();
        // Warmup=0(done), Ex1=0(done), Ex2=1(current), Cooldown=2(upcoming)
        Test.assertEqual(0, WorkoutModels.parseNum(items1[0], "status", -1));
        Test.assertEqual(0, WorkoutModels.parseNum(items1[1], "status", -1));
        Test.assertEqual(1, WorkoutModels.parseNum(items1[2], "status", -1));
        Test.assertEqual(2, WorkoutModels.parseNum(items1[3], "status", -1));

        // Open timeline -> centers on index 2 (Ex2), scroll up to 1, scroll down to 3, close
        view.openOrScrollTimeline(-1);
        Test.assert(view.isTimelineOpen());
        Test.assertEqual(2, view.getTimelineScrollIdx());
        view.openOrScrollTimeline(-1);
        Test.assertEqual(1, view.getTimelineScrollIdx());
        view.openOrScrollTimeline(1);
        view.openOrScrollTimeline(1);
        Test.assertEqual(3, view.getTimelineScrollIdx());
        view.closeTimeline();
        Test.assert(!view.isTimelineOpen());

        view.finalizeDiscard();
        resetStorageAndPrefs();
        logger.debug("Full-day timeline statuses & navigation OK");
        return true;
    }

    // -------------------------------------------------------------------------
    // 17. Adaptive Coach: Biometric Zones, Age 46 Joint-Safe Streak, Steps & Deload
    // -------------------------------------------------------------------------
    (:test)
    function testAdaptiveCoachBiometricsDoubleProgressionAndDeload(logger as Test.Logger) as Boolean {
        resetStorageAndPrefs();
        var sync = new SyncService();

        // 1. Muscle-group & weight-aware gradations: +1 kg (isolation), +2.5 kg (upper), +5 kg (heavy legs)
        Test.assertEqual(1.0f, AdaptiveCoach.getWeightStepKg("Плечи", 14.0f));
        Test.assertEqual(1.0f, AdaptiveCoach.getWeightStepKg("Shoulders", 20.0f));
        Test.assertEqual(2.5f, AdaptiveCoach.getWeightStepKg("Спина", 50.0f));
        Test.assertEqual(5.0f, AdaptiveCoach.getWeightStepKg("Ноги", 100.0f));

        // 2. Tanaka HRmax * 78% for age 46 => round((208 - 32.2) * 0.78) = 137 bpm
        Test.assertEqual(137, AdaptiveCoach.getHrRecoveryThresholdBpm(46));

        // 3. Age 46 + fat_loss requires 2 consecutive clean sessions before weight bump
        AdaptiveCoach.setMockBiometrics(46, 92.0f, 78, 4, 28); // ZONE_GREEN
        var snapGreen = AdaptiveCoach.getReadinessSnapshot();
        Test.assertEqual(AdaptiveCoach.ZONE_GREEN, snapGreen.zone);

        var exPull = new WorkoutModels.PlannedExercise("lat_pulldown", "Тяга верх. блока", "Спина", 2, 0, 15, 50.0f, 90, false, false, false, 0, "");
        var exRaise = new WorkoutModels.PlannedExercise("lateral_raise", "Махи в стороны", "Плечи", 2, 0, 15, 6.0f, 90, false, false, false, 0, "");
        var plan = new WorkoutModels.DayPlan("d1", "1: Спина", 0, 0, 0, [exPull, exRaise]);

        var sets1 = [
            new WorkoutModels.CompletedSet(0, "lat_pulldown", "Тяга", 1, 15, 50.0f, 35, 0, false, false, false),
            new WorkoutModels.CompletedSet(0, "lat_pulldown", "Тяга", 2, 15, 50.0f, 38, 90, false, false, false),
            new WorkoutModels.CompletedSet(1, "lateral_raise", "Махи", 1, 15, 6.0f, 30, 90, false, false, false),
            new WorkoutModels.CompletedSet(1, "lateral_raise", "Махи", 2, 15, 6.0f, 32, 90, false, false, false)
        ] as Array<WorkoutModels.CompletedSet>;

        // After 1st clean session at age 46: streak=1 -> NO premature weight bump yet!
        AdaptiveCoach.recordWorkoutOutcome(plan, sets1);
        var sugsAfter1 = AdaptiveCoach.computePlanSuggestions(plan, snapGreen, "fat_loss");
        Test.assertEqual(0, sugsAfter1.size());

        // After 2nd clean session: streak=2 -> BOTH exercises mature with tailored steps (+2.5 kg & +1.0 kg)
        // and targetReps resets to bottom of corridor (12 for top=15)!
        AdaptiveCoach.recordWorkoutOutcome(plan, sets1);
        var sugsAfter2 = AdaptiveCoach.computePlanSuggestions(plan, snapGreen, "fat_loss");
        Test.assertEqual(2, sugsAfter2.size());
        Test.assertEqual(52.5f, sugsAfter2[0].newWeightKg);
        Test.assertEqual(12, sugsAfter2[0].newReps);
        Test.assertEqual(7.0f, sugsAfter2[1].newWeightKg);
        Test.assertEqual(12, sugsAfter2[1].newReps);

        // In ZONE_YELLOW (BB=45, recov=18h), progression is held back
        AdaptiveCoach.setMockBiometrics(46, 92.0f, 45, 18, 40);
        var snapYellow = AdaptiveCoach.getReadinessSnapshot();
        Test.assertEqual(AdaptiveCoach.ZONE_YELLOW, snapYellow.zone);
        Test.assertEqual(0, AdaptiveCoach.computePlanSuggestions(plan, snapYellow, "fat_loss").size());

        // Apply suggestions in ZONE_GREEN -> updates weights & persists to SyncService
        AdaptiveCoach.applySuggestions(plan, sugsAfter2, sync);
        Test.assertEqual(52.5f, plan.exercises[0].weightKg);
        Test.assertEqual(12, plan.exercises[0].targetReps);
        Test.assertEqual(52.5f, sync.getSavedWeight("lat_pulldown", 50.0f));

        // 4. ZONE_RED Auto-Deload (-1 set min 2, -10% weight) does NOT overwrite saved working weight!
        var deloadEx = new WorkoutModels.PlannedExercise("lat_pulldown", "Тяга", "Спина", 4, 0, 15, 52.5f, 90, false, false, false, 0, "");
        var deloadPlan = new WorkoutModels.DayPlan("d1", "1: Спина", 0, 0, 0, [deloadEx]);
        AdaptiveCoach.setMockBiometrics(46, 92.0f, 24, 34, 72);
        var snapRed = AdaptiveCoach.getReadinessSnapshot();
        Test.assertEqual(AdaptiveCoach.ZONE_RED, snapRed.zone);
        AdaptiveCoach.applyDeloadToSession(deloadPlan);
        Test.assert(deloadPlan.isDeloadSession);
        Test.assertEqual(3, deloadPlan.exercises[0].targetSets);
        Test.assertEqual(47.5f, deloadPlan.exercises[0].weightKg);
        Test.assertEqual(52.5f, sync.getSavedWeight("lat_pulldown", 50.0f));

        AdaptiveCoach.clearMockBiometrics();
        resetStorageAndPrefs();
        logger.debug("AdaptiveCoach biometrics, double progression & deload OK");
        return true;
    }
}