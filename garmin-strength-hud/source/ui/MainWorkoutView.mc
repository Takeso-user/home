import Toybox.Activity;
import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class MainWorkoutView extends WatchUi.View {

    // Palette optimized for Garmin MIP (Fenix 7X) & AMOLED (Epix 2)
    private const COL_BG = Graphics.COLOR_BLACK;
    private const COL_TEXT = Graphics.COLOR_WHITE;
    private const COL_MUTED = 0xAAAAAA;
    private const COL_DIVIDER = 0x333333;
    private const COL_ACTIVE = 0x00DD00;
    private const COL_REST = 0xFFAA00;
    private const COL_TRANS = 0x00BBFF;
    private const COL_CARDIO = 0x00CCAA;
    private const COL_OVERTIME = 0xFF2222;
    private const COL_HR = 0xFF4444;

    private var _plan as WorkoutModels.DayPlan;
    private var _syncService as SyncService;
    private var _repCounter as RepCounter;
    private var _fitRecorder as FitRecorder;
    private var _voice as VoicePromptService;
    private var _timer as Timer.Timer;

    // Core Workout State
    private var _state as WorkoutModels.WorkoutState = WorkoutModels.STATE_READY;
    private var _stateBeforeSummary as WorkoutModels.WorkoutState = WorkoutModels.STATE_READY;
    private var _restMode as WorkoutModels.RestMode;
    private var _exerciseIdx as Number = 0;
    private var _unilateralSide as Number = 1; // 1 = 1st arm, 2 = 2nd arm
    private var _side1Reps as Number = 0;
    private var _side1DurSec as Number = 0;

    // Always-on Timers (1 Hz precision)
    private var _totalWorkoutSec as Number = 0;
    private var _phaseSec as Number = 0;         // Elapsed seconds in current state
    private var _phaseTargetSec as Number = 0;   // Target seconds for rest/transition/cardio
    private var _lastSetDurationSec as Number = 0;
    private var _lastRestDurationSec as Number = 0;
    private var _transitionToCooldown as Boolean = false;
    private var _lastSetEditable as Boolean = false;

    // Accidental-press rollback & bounce protection
    private var _lastPrimaryActionMs as Number = 0;
    private var _canRollbackToRest as Boolean = false;
    private var _savedPreSetState as WorkoutModels.WorkoutState = WorkoutModels.STATE_READY;
    private var _savedPreSetPhaseSec as Number = 0;
    private var _savedPreSetTargetSec as Number = 0;
    private var _pendingFitSet as WorkoutModels.CompletedSet?;

    // Pause mode state
    private var _isPaused as Boolean = false;
    private var _pauseElapsedSec as Number = 0;
    private var _pausedDuringActiveSet as Boolean = false;

    // Deferred view transitions (executed cleanly in onShow after submenus pop)
    private var _exitToLaunchPending as Boolean = false;
    private var _openSummaryPending as Boolean = false;

    // Alert deduplication flags
    private var _warn10Fired as Boolean = false;
    private var _zeroFired as Boolean = false;

    // Session totals & log
    private var _completedSets as Array<WorkoutModels.CompletedSet>;
    private var _totalReps as Number = 0;
    private var _totalVolumeKg as Float = 0.0f;

    // Ephemeral toast banner (e.g., "+1 повт", "Вес: 50 kg", "Сет удален")
    private var _toastMsg as String = "";
    private var _toastTicks as Number = 0;

    // Cached layout coordinates (computed once in onLayout, zero alloc in onUpdate)
    private var _w as Number = 280;
    private var _h as Number = 280;
    private var _cx as Number = 140;
    private var _cy as Number = 140;
    private var _r as Number = 140;
    private var _yTotal as Number = 22;
    private var _yMeta as Number = 47;
    private var _yDiv1 as Number = 61;
    private var _yTitle as Number = 76;
    private var _ySetPill as Number = 100;
    private var _yDiv2 as Number = 113;
    private var _yHero as Number = 143;
    private var _yHeroSub as Number = 172;
    private var _yDiv3 as Number = 186;
    private var _ySecondary as Number = 204;
    private var _yHint as Number = 228;
    private var _yFooter as Number = 253;

    // Cached truncated title to avoid per-frame loops
    private var _cachedTitleRaw as String = "";
    private var _cachedTitleFit as String = "";

    public function initialize(plan as WorkoutModels.DayPlan, syncService as SyncService) {
        View.initialize();
        _plan = plan;
        _syncService = syncService;
        _completedSets = [] as Array<WorkoutModels.CompletedSet>;
        _restMode = syncService.getConfiguredRestMode();
        _repCounter = new RepCounter(syncService.getAutoRepEnabled(), method(:onAutoRepDetected));
        _fitRecorder = new FitRecorder();
        _voice = new VoicePromptService(syncService.getVoicePromptsEnabled());
        _timer = new Timer.Timer();

        // Start native FIT strength recording immediately
        _fitRecorder.startSession(plan.title);
        _voice.sayWorkoutStart(plan);

        // Determine initial state: Warm-up (10 min) or Ready at Exercise 1
        if (plan.warmupSec > 0) {
            enterState(WorkoutModels.STATE_WARMUP, plan.warmupSec);
        } else {
            enterState(WorkoutModels.STATE_READY, 0);
        }

        _timer.start(method(:onTimerTick), 1000, true);
    }

    public function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2;
        _cy = _h / 2;
        _r = (_w < _h ? _w : _h) / 2;

        _yTotal = (_h * 8) / 100;
        _yMeta = (_h * 17) / 100;
        _yDiv1 = (_h * 22) / 100;
        _yTitle = (_h * 27) / 100;
        _ySetPill = (_h * 36) / 100;
        _yDiv2 = (_h * 41) / 100;
        _yHero = (_h * 51) / 100;
        _yHeroSub = (_h * 62) / 100;
        _yDiv3 = (_h * 67) / 100;
        _ySecondary = (_h * 73) / 100;
        _yHint = (_h * 82) / 100;
        _yFooter = (_h * 91) / 100;
        _cachedTitleRaw = "";
    }

    public function onShow() as Void {
        if (_exitToLaunchPending) {
            _exitToLaunchPending = false;
            returnToLaunchScreen();
            return;
        }
        if (_openSummaryPending) {
            _openSummaryPending = false;
            openSummary();
            return;
        }
    }

    public function requestDiscardAndExit() as Void {
        finalizeDiscard();
        _exitToLaunchPending = true;
    }

    public function requestOpenSummary() as Void {
        _openSummaryPending = true;
    }

    public function returnToLaunchScreen() as Void {
        stopTimers();
        var launchView = new LaunchMenuView(_syncService);
        var launchDelegate = new LaunchMenuDelegate(launchView, _syncService);
        WatchUi.switchToView(launchView, launchDelegate, WatchUi.SLIDE_RIGHT);
    }

    public function stopTimers() as Void {
        _timer.stop();
        _repCounter.stopSet();
    }

    // --- Accessors for Delegates and SummaryView ---
    public function getState() as WorkoutModels.WorkoutState { return _state; }
    public function getPlan() as WorkoutModels.DayPlan { return _plan; }
    public function getCurrentExerciseIndex() as Number { return _exerciseIdx; }
    public function getCompletedSets() as Array<WorkoutModels.CompletedSet> { return _completedSets; }
    public function getTotalWorkoutSec() as Number { return _totalWorkoutSec; }
    public function getTotalSets() as Number { return _completedSets.size(); }
    public function getTotalReps() as Number { return _totalReps; }
    public function getTotalVolumeKg() as Float { return _totalVolumeKg; }
    public function getRestMode() as WorkoutModels.RestMode { return _restMode; }
    public function getAutoRepEnabled() as Boolean { return _repCounter.isEnabled(); }
    public function getVoicePromptsEnabled() as Boolean { return _voice.isEnabled(); }
    public function canRollbackToRest() as Boolean { return _canRollbackToRest; }
    public function getSyncService() as SyncService { return _syncService; }
    public function isPaused() as Boolean { return _isPaused; }
    public function getHeight() as Number { return _h; }

    public function getCurrentExercise() as WorkoutModels.PlannedExercise? {
        if (_exerciseIdx >= 0 && _exerciseIdx < _plan.exercises.size()) {
            return _plan.exercises[_exerciseIdx];
        }
        return null;
    }

    public function getCompletedExerciseCount() as Number {
        var count = 0;
        for (var i = 0; i < _plan.exercises.size(); i++) {
            if (_plan.exercises[i].isDone || _plan.exercises[i].completedSets > 0) {
                count += 1;
            }
        }
        return count;
    }

    public function showToast(msg as String) as Void {
        _toastMsg = msg;
        _toastTicks = 2;
        WatchUi.requestUpdate();
    }

    // --- 1 Hz Timer Tick ---
    public function onTimerTick() as Void {
        if (_toastTicks > 0) {
            _toastTicks -= 1;
            if (_toastTicks == 0) {
                _toastMsg = "";
            }
        }

        if (_isPaused) {
            // Freeze workout & phase timers; track pause duration separately
            _pauseElapsedSec += 1;
            WatchUi.requestUpdate();
            return;
        }

        _totalWorkoutSec += 1;
        _phaseSec += 1;

        handleTimerAlerts();
        WatchUi.requestUpdate();
    }

    // --- Pause / Resume Mode ---
    public function pauseWorkout() as Void {
        if (_isPaused) {
            return;
        }
        _isPaused = true;
        _pauseElapsedSec = 0;
        _pausedDuringActiveSet = (_state == WorkoutModels.STATE_ACTIVE_SET);
        if (_pausedDuringActiveSet) {
            _repCounter.stopSet();
        }
        _fitRecorder.pauseSession();
        vibrateDouble(60, 120);
        _voice.sayPause(true);
        WatchUi.requestUpdate();
    }

    public function resumeWorkout() as Void {
        if (!_isPaused) {
            return;
        }
        _isPaused = false;
        _fitRecorder.resumeSession();
        if (_pausedDuringActiveSet && _state == WorkoutModels.STATE_ACTIVE_SET) {
            var savedReps = _repCounter.getReps();
            _repCounter.startSet();
            _repCounter.adjustReps(savedReps);
        }
        _pausedDuringActiveSet = false;
        vibrateSingle(75, 160);
        _voice.sayPause(false);
        showToast("Продолжаем!");
    }

    private function handleTimerAlerts() as Void {
        var isRestLike = (_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION);
        var isCardio = (_state == WorkoutModels.STATE_WARMUP || _state == WorkoutModels.STATE_COOLDOWN);

        if (isRestLike && _restMode == WorkoutModels.REST_MODE_FREE) {
            // Free stopwatch mode: gentle single pulse every 60 seconds
            if (_phaseSec > 0 && (_phaseSec % 60) == 0) {
                vibrateSingle(45, 120);
                _voice.sayFreeRestMinute(_phaseSec);
            }
            return;
        }

        if ((isRestLike || isCardio) && _phaseTargetSec > 0) {
            var remaining = _phaseTargetSec - _phaseSec;
            if (remaining == 10 && !_warn10Fired) {
                _warn10Fired = true;
                vibrateSingle(50, 120);
                _voice.sayWarn10(_state, getCurrentExercise());
            } else if (remaining <= 0 && !_zeroFired) {
                _zeroFired = true;
                vibrateDouble(90, 220);
                _voice.sayTimerDone(_state, getCurrentExercise());
            }
        }
    }

    public function onAutoRepDetected() as Void {
        WatchUi.requestUpdate();
    }

    // --- Core State Machine Transitions ---
    private function enterState(newState as WorkoutModels.WorkoutState, targetSec as Number) as Void {
        _state = newState;
        _phaseSec = 0;
        _phaseTargetSec = targetSec;
        _warn10Fired = false;
        _zeroFired = false;
        WatchUi.requestUpdate();
    }

    // Triggered by START or LAP button (500ms anti-bounce guard)
    public function onPrimaryAction() as Void {
        var nowMs = System.getTimer();
        if ((nowMs - _lastPrimaryActionMs) < 500) {
            return;
        }
        _lastPrimaryActionMs = nowMs;

        if (_isPaused) {
            resumeWorkout();
            return;
        }

        if (_state == WorkoutModels.STATE_WARMUP) {
            _fitRecorder.logCardioLap(1001, _phaseSec);
            vibrateSingle(60, 140);
            _transitionToCooldown = false;
            _lastSetEditable = false;
            _canRollbackToRest = false;
            if (_plan.transitionRestSec > 0) {
                enterState(WorkoutModels.STATE_TRANSITION, _plan.transitionRestSec);
                _voice.sayTransition(getCurrentExercise(), false, _plan.transitionRestSec);
            } else {
                enterState(WorkoutModels.STATE_READY, 0);
            }
            return;
        }

        if (_state == WorkoutModels.STATE_TRANSITION) {
            flushPendingFitLap(_phaseSec);
            _savedPreSetState = WorkoutModels.STATE_TRANSITION;
            _savedPreSetPhaseSec = _phaseSec;
            _savedPreSetTargetSec = _phaseTargetSec;
            _canRollbackToRest = true;
            _lastRestDurationSec = _phaseSec;
            _lastSetEditable = false;
            vibrateSingle(60, 120);
            if (_transitionToCooldown) {
                _transitionToCooldown = false;
                _canRollbackToRest = false;
                if (_plan.cooldownSec > 0) {
                    enterState(WorkoutModels.STATE_COOLDOWN, _plan.cooldownSec);
                } else {
                    openSummary();
                }
            } else {
                enterState(WorkoutModels.STATE_READY, 0);
            }
            return;
        }

        if (_state == WorkoutModels.STATE_READY) {
            flushPendingFitLap(_lastRestDurationSec);
            startActiveSet(false);
            return;
        }

        if (_state == WorkoutModels.STATE_ACTIVE_SET) {
            completeActiveSet();
            return;
        }

        if (_state == WorkoutModels.STATE_REST) {
            flushPendingFitLap(_phaseSec);
            _savedPreSetState = WorkoutModels.STATE_REST;
            _savedPreSetPhaseSec = _phaseSec;
            _savedPreSetTargetSec = _phaseTargetSec;
            _canRollbackToRest = true;
            _lastRestDurationSec = _phaseSec;
            _lastSetEditable = false;
            startActiveSet(true);
            return;
        }

        if (_state == WorkoutModels.STATE_COOLDOWN) {
            flushPendingFitLap(0);
            _fitRecorder.logCardioLap(1002, _phaseSec);
            vibrateDouble(80, 180);
            openSummary();
            return;
        }
    }

    private function flushPendingFitLap(restAfterSec as Number) as Void {
        var pending = _pendingFitSet;
        if (pending != null) {
            _fitRecorder.logSetLap(
                pending.exerciseId,
                pending.setNumber,
                pending.reps,
                pending.bodyweight ? 0.0f : pending.weightKg,
                pending.durationSec,
                (pending.restBeforeSec > 0) ? pending.restBeforeSec : restAfterSec
            );
            _pendingFitSet = null;
        }
    }

    private function startActiveSet(preserveRollback as Boolean) as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            openSummary();
            return;
        }

        if (!preserveRollback) {
            _canRollbackToRest = (_savedPreSetState == WorkoutModels.STATE_TRANSITION && _canRollbackToRest);
        }

        // Persist working weight for this exercise ID
        if (!ex.bodyweight && ex.weightKg > 0.0f) {
            _syncService.saveWorkingWeight(ex.id, ex.weightKg);
        }

        _unilateralSide = 1;
        _side1Reps = 0;
        _side1DurSec = 0;
        _lastSetEditable = false;
        _repCounter.startSet();
        vibrateSingle(70, 140);
        _voice.saySetStart(ex, ex.completedSets + 1);
        enterState(WorkoutModels.STATE_ACTIVE_SET, 0);
    }

    // Restart the currently active set from 00:00 and 0 reps (accidental early start / botched rep)
    public function restartActiveSet() as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        _repCounter.stopSet();
        _unilateralSide = 1;
        _side1Reps = 0;
        _side1DurSec = 0;
        _repCounter.startSet();
        vibrateDouble(65, 110);
        enterState(WorkoutModels.STATE_ACTIVE_SET, 0);
        showToast("Подход заново!");
    }

    // Cancel an accidentally started set (or Ready transition) and return to previous Rest timer
    public function cancelToPreviousRest() as Boolean {
        if (!_canRollbackToRest) {
            showToast("Нет отдыха для возврата");
            return false;
        }
        _repCounter.stopSet();
        _state = _savedPreSetState;
        _phaseSec = _savedPreSetPhaseSec;
        _phaseTargetSec = _savedPreSetTargetSec;
        _warn10Fired = (_phaseTargetSec > 0 && (_phaseTargetSec - _phaseSec) <= 10);
        _zeroFired = (_phaseTargetSec > 0 && (_phaseTargetSec - _phaseSec) <= 0);
        _canRollbackToRest = false;
        _lastSetEditable = (_completedSets.size() > 0);
        vibrateSingle(55, 120);
        showToast("Возврат к отдыху");
        return true;
    }

    // Undo the last completed set (if finished accidentally) and immediately restart or get ready
    public function redoLastSet(startImmediately as Boolean) as Boolean {
        if (!deleteLastSetInternal()) {
            showToast("Нет сета для повтора");
            return false;
        }
        var ex = getCurrentExercise();
        var setNum = (ex != null) ? (ex.completedSets + 1) : 1;
        if (startImmediately) {
            startActiveSet(false);
            showToast("Заново: сет " + setNum.format("%d"));
        } else {
            enterState(WorkoutModels.STATE_READY, 0);
            showToast("Сет " + setNum.format("%d") + " готов заново");
        }
        return true;
    }

    private function completeActiveSet() as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }

        // Handle unilateral exercise (e.g. One-Arm Dumbbell Row: Arm 1 -> immediate Arm 2 without rest)
        if (ex.unilateral && _unilateralSide == 1) {
            _side1Reps = _repCounter.getReps();
            _side1DurSec = _phaseSec;
            _unilateralSide = 2;
            _repCounter.stopSet();
            _repCounter.startSet();
            _phaseSec = 0;
            vibrateDouble(60, 100);
            _voice.saySwitchArm();
            showToast("Смена руки: 2/2");
            return;
        }

        var side2Reps = _repCounter.getReps();
        var setDur = _phaseSec + _side1DurSec;
        _repCounter.stopSet();

        // If accelerometer detected 0 reps (e.g. Leg Press or Ab Machine where wrist is stationary),
        // pre-fill targetReps so user doesn't have to tap 15 times; 1-click UP/DOWN still adjusts during rest!
        var finalReps = side2Reps;
        if (ex.unilateral) {
            if (_side1Reps > 0 && side2Reps > 0) {
                finalReps = (_side1Reps + side2Reps) / 2;
            } else if (_side1Reps > 0) {
                finalReps = _side1Reps;
            } else if (side2Reps > 0) {
                finalReps = side2Reps;
            } else {
                finalReps = ex.targetReps;
            }
        } else if (finalReps == 0) {
            finalReps = ex.targetReps;
        }

        ex.completedSets += 1;
        _lastSetDurationSec = setDur;

        var completed = new WorkoutModels.CompletedSet(
            _exerciseIdx,
            ex.id,
            ex.name,
            ex.completedSets,
            finalReps,
            ex.weightKg,
            setDur,
            _lastRestDurationSec,
            ex.bodyweight
        );
        _completedSets.add(completed);
        recalculateTotals();
        _lastSetEditable = true;
        _canRollbackToRest = false;

        // Defer FIT lap write until next set/save so rep corrections & accidental-set undos stay clean!
        _pendingFitSet = completed;

        vibrateSingle(80, 180);

        // Check if exercise sets are complete (skipLastRestStep -> go straight to transition rest)
        if (ex.completedSets >= ex.targetSets) {
            ex.isDone = true;
            var nextIdx = findNextUnfinishedExercise(_exerciseIdx);
            if (nextIdx >= 0) {
                _exerciseIdx = nextIdx;
                _transitionToCooldown = false;
                if (_plan.transitionRestSec > 0) {
                    enterState(WorkoutModels.STATE_TRANSITION, _plan.transitionRestSec);
                    _voice.sayTransition(getCurrentExercise(), false, _plan.transitionRestSec);
                } else {
                    enterState(WorkoutModels.STATE_READY, 0);
                }
            } else {
                // All strength exercises finished!
                _transitionToCooldown = true;
                if (_plan.cooldownSec > 0) {
                    if (_plan.transitionRestSec > 0) {
                        enterState(WorkoutModels.STATE_TRANSITION, _plan.transitionRestSec);
                        _voice.sayTransition(null, true, _plan.transitionRestSec);
                    } else {
                        enterState(WorkoutModels.STATE_COOLDOWN, _plan.cooldownSec);
                    }
                } else {
                    openSummary();
                }
            }
        } else {
            // Intra-set rest (e.g., 1:30)
            enterState(WorkoutModels.STATE_REST, ex.restSec);
            _voice.sayRestStart(ex.restSec, ex.completedSets, ex.targetSets);
        }
    }

    private function findNextUnfinishedExercise(fromIdx as Number) as Number {
        var total = _plan.exercises.size();
        for (var i = fromIdx + 1; i < total; i++) {
            if (!_plan.exercises[i].isDone) {
                return i;
            }
        }
        for (var j = 0; j < fromIdx; j++) {
            if (!_plan.exercises[j].isDone) {
                return j;
            }
        }
        return -1;
    }

    // --- 1-Click UP / DOWN Adjustments (Zero-Menu!) ---
    public function onAdjustUp() as Void {
        if (_isPaused) {
            return;
        }
        if (_state == WorkoutModels.STATE_READY) {
            adjustWeightSmart(true);
        } else if (_state == WorkoutModels.STATE_ACTIVE_SET) {
            _repCounter.adjustReps(1);
            WatchUi.requestUpdate();
        } else if ((_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION) && _lastSetEditable) {
            adjustLastSetReps(1);
        } else if (_state == WorkoutModels.STATE_TRANSITION && !_transitionToCooldown) {
            adjustWeightSmart(true);
        }
    }

    public function onAdjustDown() as Void {
        if (_isPaused) {
            return;
        }
        if (_state == WorkoutModels.STATE_READY) {
            adjustWeightSmart(false);
        } else if (_state == WorkoutModels.STATE_ACTIVE_SET) {
            _repCounter.adjustReps(-1);
            WatchUi.requestUpdate();
        } else if ((_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION) && _lastSetEditable) {
            adjustLastSetReps(-1);
        } else if (_state == WorkoutModels.STATE_TRANSITION && !_transitionToCooldown) {
            adjustWeightSmart(false);
        }
    }

    private function adjustWeightSmart(increase as Boolean) as Void {
        var ex = getCurrentExercise();
        if (ex == null || ex.bodyweight) {
            return;
        }
        // Smart step: 1 kg below 20 kg (dumbbells), 2.5 kg at or above 20 kg (machines/barbells)
        var step = (ex.weightKg < 20.0f) ? 1.0f : 2.5f;
        if (!increase && ex.weightKg == 20.0f) {
            step = 1.0f;
        }
        adjustCurrentWeight(increase ? step : -step);
    }

    public function adjustCurrentWeight(delta as Float) as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        ex.bodyweight = false;
        var next = ex.weightKg + delta;
        if (next < 0.0f) {
            next = 0.0f;
        }
        ex.weightKg = next;
        if (next > 0.0f) {
            _syncService.saveWorkingWeight(ex.id, next);
        }
        showToast("Вес: " + WorkoutModels.formatWeight(ex.weightKg, false));
    }

    public function toggleCurrentBodyweight() as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        ex.bodyweight = !ex.bodyweight;
        if (ex.bodyweight) {
            ex.weightKg = 0.0f;
            showToast("Собственный вес");
        } else {
            showToast("Вес: " + WorkoutModels.formatWeight(ex.weightKg, false));
        }
    }

    private function adjustLastSetReps(delta as Number) as Void {
        var n = _completedSets.size();
        if (n == 0) {
            return;
        }
        var last = _completedSets[n - 1];
        var next = last.reps + delta;
        if (next < 0) {
            next = 0;
        }
        last.reps = next;
        recalculateTotals();
        showToast("Повт: " + next.format("%d"));
    }

    // --- Action Menu & Live On-the-Fly Workout Editor Commands ---
    private function deleteLastSetInternal() as Boolean {
        var n = _completedSets.size();
        if (n == 0) {
            return false;
        }
        var last = _completedSets[n - 1];
        if (_pendingFitSet == last) {
            _pendingFitSet = null;
        }
        var newArr = [] as Array<WorkoutModels.CompletedSet>;
        for (var i = 0; i < n - 1; i++) {
            newArr.add(_completedSets[i]);
        }
        _completedSets = newArr;

        if (last.exerciseIndex >= 0 && last.exerciseIndex < _plan.exercises.size()) {
            var ex = _plan.exercises[last.exerciseIndex];
            if (ex.completedSets > 0) {
                ex.completedSets -= 1;
            }
            ex.isDone = false;
            _exerciseIdx = last.exerciseIndex;
        }

        recalculateTotals();
        _lastSetEditable = false;
        _transitionToCooldown = false;
        _repCounter.stopSet();
        return true;
    }

    public function deleteLastSet() as Boolean {
        if (!deleteLastSetInternal()) {
            showToast("Нет подходов");
            return false;
        }
        enterState(WorkoutModels.STATE_READY, 0);
        showToast("Подход удален");
        return true;
    }

    // Live edit current exercise target sets (+1 / -1)
    public function adjustCurrentTargetSets(delta as Number) as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        var next = ex.targetSets + delta;
        if (next < 1) {
            next = 1;
        }
        if (next > 20) {
            next = 20;
        }
        ex.targetSets = next;
        ex.isDone = (ex.completedSets >= ex.targetSets);
        showToast("Подходов: " + next.format("%d"));
    }

    // Live edit current exercise target reps
    public function adjustCurrentTargetReps(delta as Number) as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        var next = ex.targetReps + delta;
        if (next < 1) {
            next = 1;
        }
        if (next > 100) {
            next = 100;
        }
        ex.targetReps = next;
        showToast("Цель: " + next.format("%d") + " повт");
    }

    // Live edit current exercise rest duration (and adapt active Rest countdown immediately!)
    public function adjustCurrentRestSec(deltaSec as Number) as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        var next = ex.restSec + deltaSec;
        if (next < 15) {
            next = 15;
        }
        if (next > 600) {
            next = 600;
        }
        ex.restSec = next;
        if (_state == WorkoutModels.STATE_REST) {
            _phaseTargetSec = next;
            _warn10Fired = ((_phaseTargetSec - _phaseSec) <= 10);
            _zeroFired = ((_phaseTargetSec - _phaseSec) <= 0);
        }
        showToast("Отдых: " + WorkoutModels.formatDuration(next));
    }

    public function toggleCurrentUnilateral() as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        ex.unilateral = !ex.unilateral;
        showToast(ex.unilateral ? "2 руки без паузы" : "Обычный подход");
    }

    // Edit any past completed set (reps, weight, or delete)
    public function editCompletedSetReps(setIdx as Number, delta as Number) as Void {
        if (setIdx < 0 || setIdx >= _completedSets.size()) {
            return;
        }
        var s = _completedSets[setIdx];
        var next = s.reps + delta;
        if (next < 0) {
            next = 0;
        }
        s.reps = next;
        recalculateTotals();
        WatchUi.requestUpdate();
    }

    public function editCompletedSetWeight(setIdx as Number, delta as Float) as Void {
        if (setIdx < 0 || setIdx >= _completedSets.size()) {
            return;
        }
        var s = _completedSets[setIdx];
        s.bodyweight = false;
        var next = s.weightKg + delta;
        if (next < 0.0f) {
            next = 0.0f;
        }
        s.weightKg = next;
        recalculateTotals();
        WatchUi.requestUpdate();
    }

    public function deleteCompletedSetAt(setIdx as Number) as Void {
        var n = _completedSets.size();
        if (setIdx < 0 || setIdx >= n) {
            return;
        }
        var removed = _completedSets[setIdx];
        if (_pendingFitSet == removed) {
            _pendingFitSet = null;
        }
        var newArr = [] as Array<WorkoutModels.CompletedSet>;
        for (var i = 0; i < n; i++) {
            if (i != setIdx) {
                newArr.add(_completedSets[i]);
            }
        }
        _completedSets = newArr;

        if (removed.exerciseIndex >= 0 && removed.exerciseIndex < _plan.exercises.size()) {
            var ex = _plan.exercises[removed.exerciseIndex];
            if (ex.completedSets > 0) {
                ex.completedSets -= 1;
            }
            ex.isDone = (ex.completedSets >= ex.targetSets);
        }
        recalculateTotals();
        showToast("Сет удален");
    }

    // Remove/skip current exercise from today's live plan
    public function removeCurrentExerciseFromPlan() as Void {
        var cur = getCurrentExercise();
        if (cur == null) {
            return;
        }
        _repCounter.stopSet();
        cur.isDone = true;
        var nextIdx = findNextUnfinishedExercise(_exerciseIdx);
        if (nextIdx >= 0) {
            _exerciseIdx = nextIdx;
            enterState(WorkoutModels.STATE_READY, 0);
            showToast("Упр. пропущено");
        } else if (_plan.cooldownSec > 0) {
            enterState(WorkoutModels.STATE_COOLDOWN, _plan.cooldownSec);
            showToast("К заминке");
        } else {
            openSummary();
        }
    }

    public function switchToExercise(index as Number) as Void {
        if (index < 0 || index >= _plan.exercises.size()) {
            return;
        }
        _repCounter.stopSet();
        _exerciseIdx = index;
        _plan.exercises[index].isDone = false;
        _transitionToCooldown = false;
        _lastSetEditable = false;
        enterState(WorkoutModels.STATE_READY, 0);
        showToast(_plan.exercises[index].name);
    }

    public function addAndSwitchMachine(machine as WorkoutModels.MachineDef) as Void {
        _repCounter.stopSet();
        var ex = _syncService.buildExerciseFromMachine(machine, 4, 12, _syncService.getBundle().defaultRestSec);
        _plan.exercises.add(ex);
        _exerciseIdx = _plan.exercises.size() - 1;
        _transitionToCooldown = false;
        _lastSetEditable = false;
        enterState(WorkoutModels.STATE_READY, 0);
        showToast("+ " + ex.name);
    }

    public function skipCurrentPhase() as Void {
        _repCounter.stopSet();
        if (_state == WorkoutModels.STATE_WARMUP) {
            _transitionToCooldown = false;
            enterState(WorkoutModels.STATE_READY, 0);
        } else if (_state == WorkoutModels.STATE_TRANSITION) {
            if (_transitionToCooldown) {
                _transitionToCooldown = false;
                if (_plan.cooldownSec > 0) {
                    enterState(WorkoutModels.STATE_COOLDOWN, _plan.cooldownSec);
                } else {
                    openSummary();
                }
            } else {
                enterState(WorkoutModels.STATE_READY, 0);
            }
        } else if (_state == WorkoutModels.STATE_COOLDOWN) {
            openSummary();
        } else {
            // Skip current exercise -> move to next unfinished
            var cur = getCurrentExercise();
            if (cur != null) {
                cur.isDone = true;
            }
            var nextIdx = findNextUnfinishedExercise(_exerciseIdx);
            if (nextIdx >= 0) {
                _exerciseIdx = nextIdx;
                enterState(WorkoutModels.STATE_READY, 0);
            } else if (_plan.cooldownSec > 0) {
                enterState(WorkoutModels.STATE_COOLDOWN, _plan.cooldownSec);
            } else {
                openSummary();
            }
        }
    }

    public function toggleRestMode() as Void {
        _restMode = (_restMode == WorkoutModels.REST_MODE_COUNTDOWN)
            ? WorkoutModels.REST_MODE_FREE
            : WorkoutModels.REST_MODE_COUNTDOWN;
        _syncService.setConfiguredRestMode(_restMode);
        showToast((_restMode == WorkoutModels.REST_MODE_COUNTDOWN) ? "Отдых: Обратный" : "Отдых: Секундом.");
    }

    public function toggleAutoRep() as Void {
        var next = !_repCounter.isEnabled();
        _repCounter.setEnabled(next);
        _syncService.setAutoRepEnabled(next);
        showToast(next ? "Авто-повт: ВКЛ" : "Авто-повт: ВЫКЛ");
    }

    public function toggleVoicePrompts() as Void {
        var next = !_voice.isEnabled();
        _voice.setEnabled(next);
        _syncService.setVoicePromptsEnabled(next);
        showToast(next ? "Голос BLE: ВКЛ" : "Голос BLE: ВЫКЛ");
    }

    public function openSummary() as Void {
        _repCounter.stopSet();
        _timer.stop();
        _stateBeforeSummary = _state;
        _state = WorkoutModels.STATE_SUMMARY;
        _voice.sayWorkoutDone(_completedSets.size(), _totalVolumeKg);
        var summaryView = new SummaryView(self);
        var summaryDelegate = new SummaryDelegate(self, summaryView);
        WatchUi.switchToView(summaryView, summaryDelegate, WatchUi.SLIDE_LEFT);
    }

    public function resumeFromSummary() as Void {
        if (_state == WorkoutModels.STATE_SUMMARY) {
            if (_stateBeforeSummary == WorkoutModels.STATE_ACTIVE_SET) {
                _state = WorkoutModels.STATE_READY;
            } else {
                _state = _stateBeforeSummary;
            }
        }
        _timer.start(method(:onTimerTick), 1000, true);
        WatchUi.requestUpdate();
    }

    public function finalizeSave() as Void {
        if (_pendingFitSet != null && _isPaused) {
            _fitRecorder.resumeSession();
        }
        flushPendingFitLap(0);
        stopTimers();
        _fitRecorder.saveSession(_totalVolumeKg, _completedSets.size());
    }

    public function finalizeDiscard() as Void {
        stopTimers();
        _fitRecorder.discardSession();
    }

    private function recalculateTotals() as Void {
        var reps = 0;
        var vol = 0.0f;
        var n = _completedSets.size();
        for (var i = 0; i < n; i++) {
            var s = _completedSets[i];
            reps += s.reps;
            vol += s.getVolume();
        }
        _totalReps = reps;
        _totalVolumeKg = vol;
    }

    // --- Vibration Helpers ---
    private function vibrateSingle(duty as Number, ms as Number) as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(duty, ms)]);
        }
    }

    private function vibrateDouble(duty as Number, ms as Number) as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([
                new Attention.VibeProfile(duty, ms),
                new Attention.VibeProfile(0, 100),
                new Attention.VibeProfile(duty, ms)
            ]);
        }
    }

    // --- Sensor Helpers ---
    private function getHeartRateText() as String {
        var hr = null;
        var actInfo = Activity.getActivityInfo();
        if (actInfo != null && actInfo.currentHeartRate != null) {
            hr = actInfo.currentHeartRate;
        }
        if (hr == null) {
            var sInfo = Sensor.getInfo();
            if (sInfo != null && sInfo.heartRate != null) {
                hr = sInfo.heartRate;
            }
        }
        if (hr instanceof Number && hr > 0) {
            return "HR " + hr.format("%d");
        }
        return "HR --";
    }

    private function getClockText() as String {
        var ct = System.getClockTime();
        return ct.hour.format("%02d") + ":" + ct.min.format("%02d");
    }

    private function getAccentColor() as Number {
        if (_state == WorkoutModels.STATE_ACTIVE_SET) {
            return COL_ACTIVE;
        } else if (_state == WorkoutModels.STATE_REST) {
            if (_restMode == WorkoutModels.REST_MODE_COUNTDOWN && _phaseTargetSec > 0 && _phaseSec > _phaseTargetSec) {
                return COL_OVERTIME;
            }
            return COL_REST;
        } else if (_state == WorkoutModels.STATE_TRANSITION) {
            if (_restMode == WorkoutModels.REST_MODE_COUNTDOWN && _phaseTargetSec > 0 && _phaseSec > _phaseTargetSec) {
                return COL_OVERTIME;
            }
            return COL_TRANS;
        } else if (_state == WorkoutModels.STATE_WARMUP || _state == WorkoutModels.STATE_COOLDOWN) {
            if (_phaseTargetSec > 0 && _phaseSec > _phaseTargetSec) {
                return COL_OVERTIME;
            }
            return COL_CARDIO;
        }
        return COL_TRANS;
    }

    private function fitTitle(dc as Graphics.Dc, raw as String) as String {
        if (raw.equals(_cachedTitleRaw) && _cachedTitleFit.length() > 0) {
            return _cachedTitleFit;
        }
        _cachedTitleRaw = raw;
        var maxWidth = (_w * 82) / 100;
        if (dc.getTextWidthInPixels(raw, Graphics.FONT_SMALL) <= maxWidth) {
            _cachedTitleFit = raw;
            return raw;
        }
        var cut = raw;
        while (cut.length() > 4 && dc.getTextWidthInPixels(cut + ".", Graphics.FONT_SMALL) > maxWidth) {
            var sub = cut.substring(0, cut.length() - 1);
            if (sub == null) {
                break;
            }
            cut = sub;
        }
        _cachedTitleFit = cut + ".";
        return _cachedTitleFit;
    }

    // =========================================================================
    // 6-ZONE ALWAYS-ON CIRCULAR STRENGTH HUD RENDERER
    // =========================================================================
    public function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(COL_BG, COL_BG);
        dc.clear();

        if (_isPaused) {
            drawPausedScreen(dc);
            return;
        }

        var accent = getAccentColor();
        var ex = getCurrentExercise();

        // 1. Perimeter Ring (Set segments OR Countdown arc)
        drawPerimeterRing(dc, ex, accent);

        // 2. ZONE 1: Persistent Top Bar — ALWAYS shows Total Workout Time + Exercise Progress + Live HR
        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            _cx,
            _yTotal,
            Graphics.FONT_TINY,
            "ОБЩ " + WorkoutModels.formatDuration(_totalWorkoutSec),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        var leftMeta = "";
        if (_state == WorkoutModels.STATE_WARMUP) {
            leftMeta = "РАЗМИНКА";
        } else if (_state == WorkoutModels.STATE_COOLDOWN) {
            leftMeta = "ЗАМИНКА";
        } else {
            var totalEx = _plan.exercises.size();
            leftMeta = "УПР " + (_exerciseIdx + 1).format("%d") + "/" + totalEx.format("%d");
        }

        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx - ((_w * 20) / 100), _yMeta, Graphics.FONT_XTINY, leftMeta, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_HR, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx + ((_w * 20) / 100), _yMeta, Graphics.FONT_XTINY, getHeartRateText(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Divider 1
        dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 36) / 100), _yDiv1, _cx + ((_w * 36) / 100), _yDiv1);

        // 3. ZONE 2: Exercise Title + Explicit Set Counter Badge
        drawTitleAndSetBadge(dc, ex, accent);

        // Colored accent divider 2
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 43) / 100), _yDiv2, _cx + ((_w * 43) / 100), _yDiv2);

        // 4. ZONE 3: Primary Focal Hero (State-specific, always crystal clear)
        drawPrimaryHero(dc, ex, accent);

        // Divider 3
        dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 40) / 100), _yDiv3, _cx + ((_w * 40) / 100), _yDiv3);

        // 5. ZONE 4: Persistent Secondary Timers & Context Bar (Set Time / Rest Time / Weight ALWAYS visible)
        drawSecondaryBar(dc, ex);

        // 6. ZONE 5: Action Hint OR Toast + Wall Clock Footer
        if (_toastMsg.length() > 0) {
            dc.setColor(COL_ACTIVE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, _yHint, Graphics.FONT_XTINY, _toastMsg, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            drawHintLine(dc);
        }

        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yFooter, Graphics.FONT_XTINY, getClockText(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawPerimeterRing(dc as Graphics.Dc, ex as WorkoutModels.PlannedExercise?, accent as Number) as Void {
        var ringR = _r - 4;
        dc.setPenWidth(5);

        // For active strength states, draw segmented arc for every set in the series
        if ((_state == WorkoutModels.STATE_READY || _state == WorkoutModels.STATE_ACTIVE_SET) && ex != null && ex.targetSets > 0) {
            var total = ex.targetSets;
            var segDeg = 360 / total;
            var gap = 5;
            var currentSetIdx = ex.completedSets; // 0-based index of set currently ready/active

            for (var i = 0; i < total; i++) {
                var startDeg = (90 - (i * segDeg) - gap + 360) % 360;
                var endDeg = (90 - ((i + 1) * segDeg) + gap + 360) % 360;

                if (i < currentSetIdx) {
                    dc.setColor(COL_ACTIVE, Graphics.COLOR_TRANSPARENT);
                } else if (i == currentSetIdx) {
                    dc.setColor((_state == WorkoutModels.STATE_ACTIVE_SET) ? Graphics.COLOR_WHITE : COL_TRANS, Graphics.COLOR_TRANSPARENT);
                } else {
                    dc.setColor(0x2A2A2A, Graphics.COLOR_TRANSPARENT);
                }
                dc.drawArc(_cx, _cy, ringR, Graphics.ARC_CLOCKWISE, startDeg, endDeg);
            }
            dc.setPenWidth(1);
            return;
        }

        // For Rest / Transition / Warm-up / Cool-down: smooth countdown or elapsed arc
        dc.setColor(0x222222, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_cx, _cy, ringR);

        if (_restMode == WorkoutModels.REST_MODE_FREE && (_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION)) {
            var modSec = _phaseSec % 60;
            if (modSec > 0) {
                var sweep = (modSec * 360) / 60;
                var endDegFree = (90 - sweep + 360) % 360;
                dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(_cx, _cy, ringR, Graphics.ARC_CLOCKWISE, 90, endDegFree);
            }
        } else if (_phaseTargetSec > 0) {
            var rem = _phaseTargetSec - _phaseSec;
            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            if (rem <= 0) {
                // Full red ring during overtime!
                dc.drawCircle(_cx, _cy, ringR);
            } else {
                var sweepRem = (rem * 360) / _phaseTargetSec;
                if (sweepRem >= 359) {
                    dc.drawCircle(_cx, _cy, ringR);
                } else if (sweepRem > 2) {
                    var endDegRem = (90 - sweepRem + 360) % 360;
                    dc.drawArc(_cx, _cy, ringR, Graphics.ARC_CLOCKWISE, 90, endDegRem);
                }
            }
        }
        dc.setPenWidth(1);
    }

    private function drawTitleAndSetBadge(dc as Graphics.Dc, ex as WorkoutModels.PlannedExercise?, accent as Number) as Void {
        var titleStr = "";
        var badgeStr = "";

        if (_state == WorkoutModels.STATE_WARMUP) {
            titleStr = "Ходьба: дорожка";
            badgeStr = "РАЗМИНКА · " + (_plan.warmupSec / 60).format("%d") + " МИН";
        } else if (_state == WorkoutModels.STATE_COOLDOWN) {
            titleStr = "Ходьба: дорожка";
            badgeStr = "ЗАМИНКА · " + (_plan.cooldownSec / 60).format("%d") + " МИН";
        } else if (_state == WorkoutModels.STATE_TRANSITION) {
            if (_transitionToCooldown) {
                titleStr = "Далее: Заминка";
                badgeStr = "ПЕРЕХОД К ДОРОЖКЕ";
            } else if (ex != null) {
                titleStr = "-> " + ex.name;
                badgeStr = "ПЕРЕХОД · " + ex.targetSets.format("%d") + "x" + ex.targetReps.format("%d") + " · " + WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight);
            }
        } else if (ex != null) {
            titleStr = ex.name;
            if (ex.unilateral && _state == WorkoutModels.STATE_ACTIVE_SET) {
                titleStr = ex.name + " [" + _unilateralSide.format("%d") + "/2]";
            }

            if (_state == WorkoutModels.STATE_READY) {
                var nextSet = ex.completedSets + 1;
                badgeStr = "ПОДХОД " + nextSet.format("%d") + " / " + ex.targetSets.format("%d") + " · ГОТОВ";
            } else if (_state == WorkoutModels.STATE_ACTIVE_SET) {
                var activeSet = ex.completedSets + 1;
                badgeStr = "ПОДХОД " + activeSet.format("%d") + " / " + ex.targetSets.format("%d") + " · РАБОТА";
            } else if (_state == WorkoutModels.STATE_REST) {
                var nextS = ex.completedSets + 1;
                badgeStr = "ОТДЫХ · ПОСЛЕ " + ex.completedSets.format("%d") + "/" + ex.targetSets.format("%d") + " -> " + nextS.format("%d");
            }
        }

        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yTitle, Graphics.FONT_SMALL, fitTitle(dc, titleStr), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _ySetPill, Graphics.FONT_XTINY, badgeStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawPrimaryHero(dc as Graphics.Dc, ex as WorkoutModels.PlannedExercise?, accent as Number) as Void {
        if (_state == WorkoutModels.STATE_ACTIVE_SET && ex != null) {
            // Dual-column hero: LEFT = Live Set Duration (huge green), RIGHT = Live Reps / Target (huge white)
            var leftX = _cx - ((_w * 23) / 100);
            var rightX = _cx + ((_w * 23) / 100);

            dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(_cx, _yDiv2 + 5, _cx, _yDiv3 - 5);

            // Left: Active Set Timer (pure digits -> FONT_NUMBER_MILD)
            dc.setColor(COL_ACTIVE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(leftX, _yHero, Graphics.FONT_NUMBER_MILD, WorkoutModels.formatDuration(_phaseSec), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(leftX, _yHeroSub, Graphics.FONT_XTINY, "ВРЕМЯ ПОДХ.", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            // Right: Live Reps / Target
            var curReps = _repCounter.getReps();
            var repStr = curReps.format("%d") + "/" + ex.targetReps.format("%d");
            dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(rightX, _yHero, Graphics.FONT_LARGE, repStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
            var repLbl = _repCounter.isEnabled() ? "АВТО ПОВТ" : "ПОВТ / ЦЕЛЬ";
            dc.drawText(rightX, _yHeroSub, Graphics.FONT_XTINY, repLbl, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        if (_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION) {
            var isOvertime = false;
            var timerText = "";
            if (_restMode == WorkoutModels.REST_MODE_FREE) {
                timerText = WorkoutModels.formatDuration(_phaseSec);
            } else {
                var rem = _phaseTargetSec - _phaseSec;
                if (rem >= 0) {
                    timerText = WorkoutModels.formatDuration(rem);
                } else {
                    isOvertime = true;
                    timerText = WorkoutModels.formatDuration(-rem);
                }
            }

            drawHeroTimer(dc, timerText, isOvertime, accent);

            // Zero-menu rep correction line immediately below rest timer!
            if (_lastSetEditable && _completedSets.size() > 0) {
                var last = _completedSets[_completedSets.size() - 1];
                dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
                dc.drawText(
                    _cx,
                    _yHeroSub,
                    Graphics.FONT_XTINY,
                    "UP/DN Повт: " + last.reps.format("%d") + " · " + WorkoutModels.formatWeight(last.weightKg, last.bodyweight),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
                );
            } else {
                dc.setColor(isOvertime ? COL_OVERTIME : COL_MUTED, Graphics.COLOR_TRANSPARENT);
                var subMode = isOvertime
                    ? "ПЕРЕБОР ОТДЫХА"
                    : ((_restMode == WorkoutModels.REST_MODE_FREE) ? "СЕКУНДОМЕР ОТДЫХА" : "ОСТАЛОСЬ ОТДЫХА");
                dc.drawText(_cx, _yHeroSub, Graphics.FONT_XTINY, subMode, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
            return;
        }

        if (_state == WorkoutModels.STATE_READY && ex != null) {
            dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, _yHero, Graphics.FONT_LARGE, WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(COL_TRANS, Graphics.COLOR_TRANSPARENT);
            var targetLine = "Цель: " + ex.targetReps.format("%d") + " повт";
            if (ex.unilateral) {
                targetLine = targetLine + " x 2 руки";
            }
            dc.drawText(_cx, _yHeroSub, Graphics.FONT_XTINY, targetLine, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        if (_state == WorkoutModels.STATE_WARMUP || _state == WorkoutModels.STATE_COOLDOWN) {
            var remC = _phaseTargetSec - _phaseSec;
            var isOverC = (remC < 0);
            var cText = isOverC ? WorkoutModels.formatDuration(-remC) : WorkoutModels.formatDuration(remC);
            drawHeroTimer(dc, cText, isOverC, accent);

            dc.setColor(isOverC ? COL_OVERTIME : COL_MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, _yHeroSub, Graphics.FONT_XTINY, "Прошло: " + WorkoutModels.formatDuration(_phaseSec), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Renders large numeric timer cleanly: FONT_NUMBER_MEDIUM lacks '+' on Fenix 7X,
    // so overtime '+' is drawn separately using FONT_LARGE.
    private function drawHeroTimer(dc as Graphics.Dc, digits as String, isOvertime as Boolean, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (!isOvertime) {
            dc.drawText(_cx, _yHero, Graphics.FONT_NUMBER_MEDIUM, digits, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var numW = dc.getTextWidthInPixels(digits, Graphics.FONT_NUMBER_MEDIUM);
        var shiftX = _cx + 7;
        dc.drawText(shiftX, _yHero, Graphics.FONT_NUMBER_MEDIUM, digits, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(shiftX - (numW / 2) - 10, _yHero, Graphics.FONT_LARGE, "+", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawSecondaryBar(dc as Graphics.Dc, ex as WorkoutModels.PlannedExercise?) as Void {
        var text = "";

        if (_state == WorkoutModels.STATE_ACTIVE_SET && ex != null) {
            // While lifting, keep BOTH Working Weight AND Last Rest duration visible!
            var restStr = (_lastRestDurationSec > 0) ? WorkoutModels.formatDuration(_lastRestDurationSec) : "--:--";
            text = WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight) + "  |  Отд: " + restStr;
        } else if (_state == WorkoutModels.STATE_REST && ex != null) {
            // While resting, keep BOTH Last Set duration AND Working Weight visible!
            text = "Подх: " + WorkoutModels.formatDuration(_lastSetDurationSec) + "  |  Отдых: " + WorkoutModels.formatDuration(_phaseSec);
        } else if (_state == WorkoutModels.STATE_TRANSITION) {
            if (_lastSetDurationSec > 0) {
                text = "Прошл. подх: " + WorkoutModels.formatDuration(_lastSetDurationSec) + " | Отд: " + WorkoutModels.formatDuration(_phaseSec);
            } else {
                text = "Отд: " + WorkoutModels.formatDuration(_phaseSec) + " | План: " + WorkoutModels.formatDuration(_phaseTargetSec);
            }
        } else if (_state == WorkoutModels.STATE_READY && ex != null) {
            var lastS = (_lastSetDurationSec > 0) ? WorkoutModels.formatDuration(_lastSetDurationSec) : "--:--";
            text = "Отд: " + WorkoutModels.formatDuration(ex.restSec) + "  |  Пред: " + lastS;
        } else if (_state == WorkoutModels.STATE_WARMUP) {
            if (ex != null) {
                text = "Далее: " + ex.name;
            }
        } else if (_state == WorkoutModels.STATE_COOLDOWN) {
            text = "Сеты: " + _completedSets.size().format("%d") + "  |  " + _totalVolumeKg.format("%.0f") + " kg";
        }

        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _ySecondary, Graphics.FONT_XTINY, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawPausedScreen(dc as Graphics.Dc) as Void {
        var ringR = _r - 4;
        dc.setPenWidth(6);
        dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_cx, _cy, ringR);
        dc.setPenWidth(1);

        // Top: frozen total workout time + live HR
        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yTotal, Graphics.FONT_TINY, "ОБЩ " + WorkoutModels.formatDuration(_totalWorkoutSec), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx - ((_w * 20) / 100), _yMeta, Graphics.FONT_XTINY, "НА ПАУЗЕ", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(COL_HR, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx + ((_w * 20) / 100), _yMeta, Graphics.FONT_XTINY, getHeartRateText(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 36) / 100), _yDiv1, _cx + ((_w * 36) / 100), _yDiv1);

        // Context of paused exercise / phase
        var ex = getCurrentExercise();
        var ctxTitle = _plan.title;
        var ctxSub = "Таймеры остановлены";
        if (_state == WorkoutModels.STATE_WARMUP) {
            ctxTitle = "Разминка (дорожка)";
        } else if (_state == WorkoutModels.STATE_COOLDOWN) {
            ctxTitle = "Заминка (дорожка)";
        } else if (ex != null) {
            ctxTitle = ex.name;
            var setNum = ex.completedSets + 1;
            if (setNum > ex.targetSets) { setNum = ex.targetSets; }
            ctxSub = "Подход " + setNum.format("%d") + "/" + ex.targetSets.format("%d") + " · " + WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight);
        }

        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yTitle, Graphics.FONT_SMALL, fitTitle(dc, ctxTitle), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _ySetPill, Graphics.FONT_XTINY, "|| ПАУЗА ТРЕНИРОВКИ ||", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 43) / 100), _yDiv2, _cx + ((_w * 43) / 100), _yDiv2);

        // Huge Pause Duration Timer
        dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yHero, Graphics.FONT_NUMBER_MEDIUM, WorkoutModels.formatDuration(_pauseElapsedSec), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yHeroSub, Graphics.FONT_XTINY, ctxSub, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 40) / 100), _yDiv3, _cx + ((_w * 40) / 100), _yDiv3);

        dc.setColor(COL_ACTIVE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _ySecondary, Graphics.FONT_TINY, "START: Продолжить", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yHint, Graphics.FONT_XTINY, "BACK: Меню / Discard", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yFooter, Graphics.FONT_XTINY, getClockText(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawHintLine(dc as Graphics.Dc) as Void {
        var hint = "";
        if (_state == WorkoutModels.STATE_ACTIVE_SET) {
            hint = "START: Стоп · MENU";
        } else if (_state == WorkoutModels.STATE_REST) {
            hint = "START: Сет · BACK";
        } else if (_state == WorkoutModels.STATE_TRANSITION) {
            hint = "START · BACK: Меню";
        } else if (_state == WorkoutModels.STATE_READY) {
            hint = "UP/DN: Вес · BACK";
        } else if (_state == WorkoutModels.STATE_WARMUP) {
            hint = "START · BACK: Меню";
        } else if (_state == WorkoutModels.STATE_COOLDOWN) {
            hint = "START · BACK: Меню";
        }

        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yHint, Graphics.FONT_XTINY, hint, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
