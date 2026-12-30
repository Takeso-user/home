import Toybox.Activity;
import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

class MainWorkoutView extends WatchUi.View {

    // Palette optimized for Garmin MIP (Fenix/Forerunner) & AMOLED (Epix/Fenix 8/Venu 3)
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
    private const COL_WARMUP_SET = 0x00CCFF;
    private const COL_TIMELINE_DONE = 0x777777;
    private const COL_TIMELINE_REM = 0xDDDDDD;
    private const COL_TIMELINE_CUR_BG = 0x162B1E;

    private var _plan as WorkoutModels.DayPlan;
    private var _syncService as SyncService;
    private var _repCounter as RepCounter;
    private var _fitRecorder as FitRecorder;
    private var _voice as VoicePromptService;
    private var _timer as Timer.Timer;

    // Core Workout State
    private var _startedAtSec as Number = 0;
    private var _state as WorkoutModels.WorkoutState = WorkoutModels.STATE_READY;
    private var _stateBeforeSummary as WorkoutModels.WorkoutState = WorkoutModels.STATE_READY;
    private var _restMode as WorkoutModels.RestMode;
    private var _exerciseIdx as Number = 0;
    private var _pendingSupersetTargetIdx as Number = -1;
    private var _unilateralSide as Number = 1;
    private var _side1Reps as Number = 0;
    private var _side1DurSec as Number = 0;

    // Always-on Timers (1 Hz precision)
    private var _totalWorkoutSec as Number = 0;
    private var _phaseSec as Number = 0;
    private var _phaseTargetSec as Number = 0;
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

    // Deferred view transitions
    private var _exitToLaunchPending as Boolean = false;
    private var _openSummaryPending as Boolean = false;

    // Alert deduplication & live HR autoregulation flags
    private var _warn10Fired as Boolean = false;
    private var _zeroFired as Boolean = false;
    private var _lastCountdownVibeSec as Number = -1;
    private var _autoStartMotion as Boolean = true;
    private var _coachEnabled as Boolean = true;
    private var _hrRecoveryThreshold as Number = 140;
    private var _hrRestExtended as Boolean = false;

    // Full-day timeline overlay state
    private var _timelineOpen as Boolean = false;
    private var _timelineScrollIdx as Number = 0;
    private var _timelineIdleTicks as Number = 0;

    // Diagnostic counters (for unit tests)
    private var _startVibeCount as Number = 0;
    private var _countdownVibeCount as Number = 0;

    // Session totals & log
    private var _completedSets as Array<WorkoutModels.CompletedSet>;
    private var _totalReps as Number = 0;
    private var _totalVolumeKg as Float = 0.0f;

    // Ephemeral toast banner
    private var _toastMsg as String = "";
    private var _toastTicks as Number = 0;

    // Cached localized strings (zero loadResource inside onUpdate)
    private var _sTotal as String = "";
    private var _sWarmup as String = "";
    private var _sCooldown as String = "";
    private var _sEx as String = "";
    private var _sCardioTitle as String = "";
    private var _sNextCooldown as String = "";
    private var _sTransCooldown as String = "";
    private var _sTrans as String = "";
    private var _sSet as String = "";
    private var _sWarmupSet as String = "";
    private var _sReady as String = "";
    private var _sWork as String = "";
    private var _sRest as String = "";
    private var _sAfter as String = "";
    private var _sSetTime as String = "";
    private var _sHoldLeft as String = "";
    private var _sHoldOver as String = "";
    private var _sAutoReps as String = "";
    private var _sRepsTarget as String = "";
    private var _sUpDnReps as String = "";
    private var _sRestOver as String = "";
    private var _sRestFree as String = "";
    private var _sRestLeft as String = "";
    private var _sGoal as String = "";
    private var _sRepsUnit as String = "";
    private var _sTwoArms as String = "";
    private var _sElapsed as String = "";
    private var _sSecRest as String = "";
    private var _sSecSet as String = "";
    private var _sSecPrev as String = "";
    private var _sSecPlan as String = "";
    private var _sSecNext as String = "";
    private var _sSecSets as String = "";
    private var _sPausedBadge as String = "";
    private var _sPausedBanner as String = "";
    private var _sTimersStopped as String = "";
    private var _sStartResume as String = "";
    private var _sBackMenuDiscard as String = "";
    private var _sHintActive as String = "";
    private var _sHintRest as String = "";
    private var _sHintReady as String = "";
    private var _sHintMenu as String = "";
    private var _sTimelineTitle as String = "";
    private var _sTimelineHint as String = "";
    private var _sToastAutoStarted as String = "";
    private var _sToastHrExtend as String = "";
    private var _sMinShort as String = "";
    private var _sSecShort as String = "";

    // Cached layout coordinates (adaptive 240px..454px)
    private var _w as Number = 280;
    private var _h as Number = 280;
    private var _cx as Number = 140;
    private var _cy as Number = 140;
    private var _r as Number = 140;
    private var _ringPen as Number = 5;
    private var _ringInset as Number = 4;
    private var _plusShift as Number = 7;
    private var _plusGap as Number = 10;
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

    // Cached truncated title
    private var _cachedTitleRaw as String = "";
    private var _cachedTitleFit as String = "";

    public function initialize(
        plan as WorkoutModels.DayPlan,
        syncService as SyncService,
        checkpoint as Dictionary?
    ) {
        View.initialize();
        _plan = plan;
        _syncService = syncService;
        _startedAtSec = Time.now().value();
        _completedSets = [] as Array<WorkoutModels.CompletedSet>;
        _restMode = syncService.getConfiguredRestMode();
        _autoStartMotion = syncService.getAutoStartMotionEnabled();
        _repCounter = new RepCounter(syncService.getAutoRepEnabled(), method(:onAutoRepDetected));
        _fitRecorder = new FitRecorder();
        _voice = new VoicePromptService(syncService.getVoicePromptsEnabled(), syncService);
        _timer = new Timer.Timer();

        loadCachedStrings();

        // Start native FIT strength recording immediately
        _fitRecorder.startSession(plan.title);

        if (checkpoint != null) {
            restoreFromCheckpoint(checkpoint);
        } else {
            var goal = syncService.getBundle().goal;
            _coachEnabled = AdaptiveCoach.isEnabled(goal);
            if (_coachEnabled) {
                var snap = AdaptiveCoach.getReadinessSnapshot();
                _hrRecoveryThreshold = AdaptiveCoach.getHrRecoveryThresholdBpm(snap.age);
            }
            _voice.sayWorkoutStart(plan);
            vibrateStart();
            if (plan.warmupSec > 0) {
                enterState(WorkoutModels.STATE_WARMUP, plan.warmupSec);
            } else {
                enterState(WorkoutModels.STATE_READY, 0);
            }
        }

        _timer.start(method(:onTimerTick), 1000, true);
    }

    private function loadCachedStrings() as Void {
        _sTotal = I18n.str(Rez.Strings.HudTotal);
        _sWarmup = I18n.str(Rez.Strings.HudWarmup);
        _sCooldown = I18n.str(Rez.Strings.HudCooldown);
        _sEx = I18n.str(Rez.Strings.HudEx);
        _sCardioTitle = I18n.str(Rez.Strings.HudCardioTitle);
        _sNextCooldown = I18n.str(Rez.Strings.HudNextCooldown);
        _sTransCooldown = I18n.str(Rez.Strings.HudTransCooldown);
        _sTrans = I18n.str(Rez.Strings.HudTrans);
        _sSet = I18n.str(Rez.Strings.HudSet);
        _sWarmupSet = I18n.str(Rez.Strings.HudWarmupSet);
        _sReady = I18n.str(Rez.Strings.HudReady);
        _sWork = I18n.str(Rez.Strings.HudWork);
        _sRest = I18n.str(Rez.Strings.HudRest);
        _sAfter = I18n.str(Rez.Strings.HudAfter);
        _sSetTime = I18n.str(Rez.Strings.HudSetTime);
        _sHoldLeft = I18n.str(Rez.Strings.HudHoldLeft);
        _sHoldOver = I18n.str(Rez.Strings.HudHoldOver);
        _sAutoReps = I18n.str(Rez.Strings.HudAutoReps);
        _sRepsTarget = I18n.str(Rez.Strings.HudRepsTarget);
        _sUpDnReps = I18n.str(Rez.Strings.HudUpDnReps);
        _sRestOver = I18n.str(Rez.Strings.HudRestOvertime);
        _sRestFree = I18n.str(Rez.Strings.HudRestFree);
        _sRestLeft = I18n.str(Rez.Strings.HudRestLeft);
        _sGoal = I18n.str(Rez.Strings.HudGoal);
        _sRepsUnit = I18n.str(Rez.Strings.HudRepsUnit);
        _sTwoArms = I18n.str(Rez.Strings.HudTwoArms);
        _sElapsed = I18n.str(Rez.Strings.HudElapsed);
        _sSecRest = I18n.str(Rez.Strings.HudSecRest);
        _sSecSet = I18n.str(Rez.Strings.HudSecSet);
        _sSecPrev = I18n.str(Rez.Strings.HudSecPrev);
        _sSecPlan = I18n.str(Rez.Strings.HudSecPlan);
        _sSecNext = I18n.str(Rez.Strings.HudSecNext);
        _sSecSets = I18n.str(Rez.Strings.HudSecSets);
        _sPausedBadge = I18n.str(Rez.Strings.HudPausedBadge);
        _sPausedBanner = I18n.str(Rez.Strings.HudPausedBanner);
        _sTimersStopped = I18n.str(Rez.Strings.HudTimersStopped);
        _sStartResume = I18n.str(Rez.Strings.HudStartResume);
        _sBackMenuDiscard = I18n.str(Rez.Strings.HudBackMenuDiscard);
        _sHintActive = I18n.str(Rez.Strings.HudHintActive);
        _sHintRest = I18n.str(Rez.Strings.HudHintRest);
        _sHintReady = I18n.str(Rez.Strings.HudHintReady);
        _sHintMenu = I18n.str(Rez.Strings.HudHintMenu);
        _sTimelineTitle = I18n.str(Rez.Strings.HudTimelineTitle);
        _sTimelineHint = I18n.str(Rez.Strings.HudTimelineHint);
        _sToastAutoStarted = I18n.str(Rez.Strings.ToastAutoStarted);
        _sToastHrExtend = I18n.str(Rez.Strings.ToastHrExtendRest);
        _sMinShort = I18n.str(Rez.Strings.UnitMinShort);
        _sSecShort = I18n.str(Rez.Strings.UnitSecShort);
    }

    private function restoreFromCheckpoint(cp as Dictionary) as Void {
        _startedAtSec = WorkoutModels.parseNum(cp, "startedAt", _startedAtSec);
        _totalWorkoutSec = WorkoutModels.parseNum(cp, "totalSec", 0);
        _exerciseIdx = WorkoutModels.parseNum(cp, "exIdx", 0);
        if (_exerciseIdx < 0 || _exerciseIdx >= _plan.exercises.size()) {
            _exerciseIdx = 0;
        }
        _lastSetDurationSec = WorkoutModels.parseNum(cp, "lsd", 0);
        _lastRestDurationSec = WorkoutModels.parseNum(cp, "lrd", 0);
        var rawSets = cp.get("sets");
        if (rawSets instanceof Array) {
            _completedSets = _syncService.parseCheckpointSets(rawSets as Array);
            recalculateTotals();
        }
        enterState(WorkoutModels.STATE_READY, 0);
        showToast(I18n.str(Rez.Strings.ToastResumed));
    }

    private function persistCheckpoint() as Void {
        _syncService.saveCheckpoint(
            _plan,
            _startedAtSec,
            _totalWorkoutSec,
            _exerciseIdx,
            _state,
            _lastSetDurationSec,
            _lastRestDurationSec,
            _completedSets
        );
    }

    public function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2;
        _cy = _h / 2;
        _r = (_w < _h ? _w : _h) / 2;

        _ringPen = (_w >= 380) ? 7 : 5;
        _ringInset = (_w >= 380) ? 6 : 4;
        _plusShift = (_w >= 380) ? 10 : 7;
        _plusGap = (_w >= 380) ? 14 : 10;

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

    // --- Accessors ---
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
    public function getAutoStartMotionEnabled() as Boolean { return _autoStartMotion; }
    public function getVoicePromptsEnabled() as Boolean { return _voice.isEnabled(); }
    public function canRollbackToRest() as Boolean { return _canRollbackToRest; }
    public function getSyncService() as SyncService { return _syncService; }
    public function isPaused() as Boolean { return _isPaused; }
    public function isTimelineOpen() as Boolean { return _timelineOpen; }
    public function getTimelineScrollIdx() as Number { return _timelineScrollIdx; }
    public function getStartVibeCount() as Number { return _startVibeCount; }
    public function getCountdownVibeCount() as Number { return _countdownVibeCount; }
    public function getPhaseSec() as Number { return _phaseSec; }
    public function getHeight() as Number { return _h; }

    (:debug)
    public function resetDebounceForTest() as Void {
        _lastPrimaryActionMs = -10000;
    }

    public function getCurrentExercise() as WorkoutModels.PlannedExercise? {
        if (_exerciseIdx >= 0 && _exerciseIdx < _plan.exercises.size()) {
            return _plan.exercises[_exerciseIdx];
        }
        return null;
    }

    public function getCompletedExerciseCount() as Number {
        var count = 0;
        for (var i = 0; i < _plan.exercises.size(); i++) {
            if (_plan.exercises[i].isDone || _plan.exercises[i].getTotalCompletedSets() > 0) {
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

        if (_timelineOpen) {
            _timelineIdleTicks += 1;
            if (_timelineIdleTicks >= 10) {
                _timelineOpen = false;
                _timelineIdleTicks = 0;
            }
        }

        if (_isPaused) {
            _pauseElapsedSec += 1;
            WatchUi.requestUpdate();
            return;
        }

        _totalWorkoutSec += 1;
        _phaseSec += 1;

        // Arm motion auto-start in free stopwatch rest after 15s of rest
        if ((_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION)
            && _restMode == WorkoutModels.REST_MODE_FREE
            && _phaseSec == 15
        ) {
            updateMotionWatcher();
        }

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
        _repCounter.stopMotionWatch();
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
        var ex = getCurrentExercise();
        if (_pausedDuringActiveSet && _state == WorkoutModels.STATE_ACTIVE_SET && (ex == null || !ex.timed)) {
            var savedReps = _repCounter.getReps();
            _repCounter.startSet();
            _repCounter.adjustReps(savedReps);
        } else {
            updateMotionWatcher();
        }
        _pausedDuringActiveSet = false;
        vibrateSingle(75, 160);
        _voice.sayPause(false);
        showToast(I18n.str(Rez.Strings.ToastResumed));
    }

    private function handleTimerAlerts() as Void {
        var ex = getCurrentExercise();
        // Timed active set countdown alerts
        if (_state == WorkoutModels.STATE_ACTIVE_SET && ex != null && ex.timed && _phaseTargetSec > 0) {
            var remSet = _phaseTargetSec - _phaseSec;
            if (remSet == 10 && !_warn10Fired) {
                _warn10Fired = true;
                _voice.sayWarn10(_state, ex);
            } else if (remSet >= 1 && remSet <= 4 && remSet != _lastCountdownVibeSec) {
                _lastCountdownVibeSec = remSet;
                vibrateCountdownTick(remSet);
            } else if (remSet <= 0 && !_zeroFired) {
                _zeroFired = true;
                vibrateStart();
                _voice.sayTimerDone(_state, ex);
            }
            return;
        }

        var isRestLike = (_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION);
        var isCardio = (_state == WorkoutModels.STATE_WARMUP || _state == WorkoutModels.STATE_COOLDOWN);

        if (isRestLike && _restMode == WorkoutModels.REST_MODE_FREE) {
            if (_phaseSec > 0 && (_phaseSec % 60) == 0) {
                _voice.sayFreeRestMinute(_phaseSec);
            }
            return;
        }

        if (isRestLike && _phaseTargetSec > 0) {
            var remaining = _phaseTargetSec - _phaseSec;
            if (_state == WorkoutModels.STATE_REST && remaining == 15 && !_hrRestExtended && _coachEnabled) {
                var liveHr = getCurrentHeartRateBpm();
                if (liveHr >= _hrRecoveryThreshold) {
                    _hrRestExtended = true;
                    _phaseTargetSec = _phaseTargetSec + 30;
                    remaining = remaining + 30;
                    showToast(_sToastHrExtend);
                }
            }
            if (remaining == 10 && !_warn10Fired) {
                _warn10Fired = true;
                _voice.sayWarn10(_state, ex);
            }
            if (remaining >= 1 && remaining <= 4 && remaining != _lastCountdownVibeSec) {
                _lastCountdownVibeSec = remaining;
                if (_timelineOpen) {
                    _timelineOpen = false;
                    _timelineIdleTicks = 0;
                }
                vibrateCountdownTick(remaining);
            } else if (remaining <= 0 && !_zeroFired) {
                _zeroFired = true;
                _voice.sayTimerDone(_state, ex);
                // Variant A: auto-start the next set/cooldown immediately when pause hits 0
                autoAdvanceFromPause();
            }
            return;
        }

        if (isCardio && _phaseTargetSec > 0) {
            var remCardio = _phaseTargetSec - _phaseSec;
            if (remCardio == 10 && !_warn10Fired) {
                _warn10Fired = true;
                _voice.sayWarn10(_state, ex);
            } else if (remCardio <= 0 && !_zeroFired) {
                _zeroFired = true;
                vibrateStart();
                _voice.sayTimerDone(_state, ex);
            }
        }
    }

    private function autoAdvanceFromPause() as Void {
        _lastPrimaryActionMs = System.getTimer();
        _timelineOpen = false;
        _timelineIdleTicks = 0;

        if (_state == WorkoutModels.STATE_TRANSITION) {
            completeTransitionAndStart();
        } else if (_state == WorkoutModels.STATE_REST) {
            completeRestAndStart();
        }
    }

    private function updateMotionWatcher() as Void {
        if (_isPaused || !_autoStartMotion) {
            _repCounter.stopMotionWatch();
            return;
        }
        var canWatchReady = (_state == WorkoutModels.STATE_READY);
        var canWatchFreeRest = ((_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION)
            && _restMode == WorkoutModels.REST_MODE_FREE
            && _phaseSec >= 15
            && !_transitionToCooldown);

        if (canWatchReady || canWatchFreeRest) {
            if (!_repCounter.isWatchingMotion()) {
                _repCounter.startMotionWatch(method(:onMotionAutoStart));
            }
        } else {
            _repCounter.stopMotionWatch();
        }
    }

    public function onMotionAutoStart(backdateSec as Number) as Void {
        if (_isPaused || !_autoStartMotion) {
            return;
        }
        var adjSec = (backdateSec > 0) ? backdateSec : 0;
        _lastPrimaryActionMs = System.getTimer();
        _timelineOpen = false;
        _timelineIdleTicks = 0;

        if (_state == WorkoutModels.STATE_READY) {
            flushPendingFitLap(_lastRestDurationSec);
            startActiveSet(false);
            _phaseSec = adjSec;
            showToast(_sToastAutoStarted);
        } else if (_state == WorkoutModels.STATE_REST) {
            completeRestAndStart();
            _phaseSec = adjSec;
            showToast(_sToastAutoStarted);
        } else if (_state == WorkoutModels.STATE_TRANSITION && !_transitionToCooldown) {
            completeTransitionAndStart();
            _phaseSec = adjSec;
            showToast(_sToastAutoStarted);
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
        _hrRestExtended = false;
        _lastCountdownVibeSec = -1;
        updateMotionWatcher();
        WatchUi.requestUpdate();
    }

    private function completeTransitionAndStart() as Void {
        flushPendingFitLap(_phaseSec);
        _savedPreSetState = WorkoutModels.STATE_TRANSITION;
        _savedPreSetPhaseSec = _phaseSec;
        _savedPreSetTargetSec = _phaseTargetSec;
        _canRollbackToRest = true;
        _lastRestDurationSec = _phaseSec;
        _lastSetEditable = false;
        if (_transitionToCooldown) {
            _transitionToCooldown = false;
            _canRollbackToRest = false;
            if (_plan.cooldownSec > 0) {
                vibrateStart();
                enterState(WorkoutModels.STATE_COOLDOWN, _plan.cooldownSec);
            } else {
                openSummary();
            }
        } else {
            // Single-press interruption & Variant A: go straight into active set!
            startActiveSet(true);
        }
    }

    private function completeRestAndStart() as Void {
        flushPendingFitLap(_phaseSec);
        _savedPreSetState = WorkoutModels.STATE_REST;
        _savedPreSetPhaseSec = _phaseSec;
        _savedPreSetTargetSec = _phaseTargetSec;
        _canRollbackToRest = true;
        _lastRestDurationSec = _phaseSec;
        _lastSetEditable = false;

        // If returning to the start of a superset round after rest, jump to partner first
        if (_pendingSupersetTargetIdx >= 0 && _pendingSupersetTargetIdx < _plan.exercises.size()) {
            _exerciseIdx = _pendingSupersetTargetIdx;
            _pendingSupersetTargetIdx = -1;
        }

        startActiveSet(true);
    }

    // Triggered by START or LAP button (700ms anti-bounce guard)
    public function onPrimaryAction() as Void {
        var nowMs = System.getTimer();
        if ((nowMs - _lastPrimaryActionMs) < 700) {
            return;
        }
        _lastPrimaryActionMs = nowMs;

        if (_isPaused) {
            resumeWorkout();
            return;
        }

        if (_state == WorkoutModels.STATE_WARMUP) {
            _fitRecorder.logCardioLap(1001, _phaseSec);
            _transitionToCooldown = false;
            _lastSetEditable = false;
            _canRollbackToRest = false;
            if (_plan.transitionRestSec > 0) {
                enterState(WorkoutModels.STATE_TRANSITION, _plan.transitionRestSec);
                _voice.sayTransition(getCurrentExercise(), false, _plan.transitionRestSec);
            } else {
                startActiveSet(false);
            }
            return;
        }

        if (_state == WorkoutModels.STATE_TRANSITION) {
            completeTransitionAndStart();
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
            completeRestAndStart();
            return;
        }

        if (_state == WorkoutModels.STATE_COOLDOWN) {
            flushPendingFitLap(0);
            _fitRecorder.logCardioLap(1002, _phaseSec);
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
                (pending.bodyweight || pending.isWarmup) ? 0.0f : pending.weightKg,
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

        var isWu = ex.isInWarmupSet();
        // Only persist working weight (do not overwrite memory with lighter warmup weight!)
        if (!isWu && !ex.bodyweight && ex.weightKg > 0.0f) {
            ex.plannedWeightKg = ex.weightKg;
            _syncService.saveWorkingWeight(ex.id, ex.weightKg);
        }

        _unilateralSide = 1;
        _side1Reps = 0;
        _side1DurSec = 0;
        _lastSetEditable = false;

        if (!ex.timed) {
            _repCounter.startSet();
        } else {
            _repCounter.stopSet();
        }

        var setNum = isWu ? (ex.completedWarmupSets + 1) : (ex.completedSets + 1);
        var total = isWu ? ex.warmupSets : ex.targetSets;
        vibrateStart();
        _voice.saySetStart(ex, setNum, total, isWu);
        enterState(WorkoutModels.STATE_ACTIVE_SET, ex.timed ? ex.targetSec : 0);
    }

    public function restartActiveSet() as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        _repCounter.stopSet();
        _unilateralSide = 1;
        _side1Reps = 0;
        _side1DurSec = 0;
        if (!ex.timed) {
            _repCounter.startSet();
        }
        vibrateDouble(65, 110);
        enterState(WorkoutModels.STATE_ACTIVE_SET, ex.timed ? ex.targetSec : 0);
        showToast(I18n.str(Rez.Strings.ToastRestarted));
    }

    public function cancelToPreviousRest() as Boolean {
        if (!_canRollbackToRest) {
            showToast(I18n.str(Rez.Strings.ToastNoRest));
            return false;
        }
        _repCounter.stopSet();
        _state = _savedPreSetState;
        _phaseSec = _savedPreSetPhaseSec;
        _phaseTargetSec = _savedPreSetTargetSec;
        _warn10Fired = (_phaseTargetSec > 0 && (_phaseTargetSec - _phaseSec) <= 10);
        _zeroFired = (_phaseTargetSec > 0 && (_phaseTargetSec - _phaseSec) <= 0);
        _lastCountdownVibeSec = -1;
        _canRollbackToRest = false;
        _lastSetEditable = (_completedSets.size() > 0);
        updateMotionWatcher();
        showToast(I18n.str(Rez.Strings.ToastBackRest));
        return true;
    }

    public function redoLastSet(startImmediately as Boolean) as Boolean {
        if (!deleteLastSetInternal()) {
            showToast(I18n.str(Rez.Strings.ToastNoSets));
            return false;
        }
        if (startImmediately) {
            startActiveSet(false);
        } else {
            enterState(WorkoutModels.STATE_READY, 0);
        }
        showToast(I18n.str(Rez.Strings.ToastRestarted));
        return true;
    }

    private function completeActiveSet() as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }

        // Unilateral exercise: Side 1 -> Side 2 without rest
        if (ex.unilateral && _unilateralSide == 1) {
            _side1Reps = _repCounter.getReps();
            _side1DurSec = _phaseSec;
            _unilateralSide = 2;
            _repCounter.stopSet();
            if (!ex.timed) {
                _repCounter.startSet();
            }
            _phaseSec = 0;
            _warn10Fired = false;
            _zeroFired = false;
            vibrateDouble(60, 100);
            _voice.saySwitchArm();
            showToast(I18n.str(Rez.Strings.ToastSwitchArm));
            return;
        }

        var side2Reps = _repCounter.getReps();
        var setDur = _phaseSec + _side1DurSec;
        _repCounter.stopSet();

        var finalReps = 0;
        if (ex.timed) {
            finalReps = 1;
        } else if (ex.unilateral) {
            if (_side1Reps > 0 && side2Reps > 0) {
                finalReps = (_side1Reps + side2Reps) / 2;
            } else if (_side1Reps > 0) {
                finalReps = _side1Reps;
            } else if (side2Reps > 0) {
                finalReps = side2Reps;
            } else {
                finalReps = ex.targetReps;
            }
        } else {
            finalReps = (side2Reps == 0) ? ex.targetReps : side2Reps;
        }

        var wasWarmup = ex.isInWarmupSet();
        var loggedWeight = ex.weightKg;
        var setNum = 1;
        if (wasWarmup) {
            ex.completedWarmupSets += 1;
            setNum = ex.completedWarmupSets;
            // Restore planned working weight when transitioning from warmup to working set 1
            if (ex.completedWarmupSets >= ex.warmupSets && ex.plannedWeightKg > 0.0f && !ex.bodyweight) {
                ex.weightKg = ex.plannedWeightKg;
            }
        } else {
            ex.completedSets += 1;
            setNum = ex.completedSets;
        }

        _lastSetDurationSec = setDur;

        var completed = new WorkoutModels.CompletedSet(
            _exerciseIdx,
            ex.id,
            ex.name,
            setNum,
            finalReps,
            loggedWeight,
            setDur,
            _lastRestDurationSec,
            ex.bodyweight,
            wasWarmup,
            ex.timed
        );
        _completedSets.add(completed);
        recalculateTotals();
        _lastSetEditable = !ex.timed;
        _canRollbackToRest = false;
        _pendingFitSet = completed;

        if (!wasWarmup && ex.completedSets >= ex.targetSets) {
            ex.isDone = true;
        }

        // --- Superset Orchestration ---
        if (ex.hasSuperset()) {
            var partnerIdx = findNextSupersetPartner(_exerciseIdx, ex);
            if (partnerIdx >= 0) {
                _exerciseIdx = partnerIdx;
                _pendingSupersetTargetIdx = -1;
                persistCheckpoint();
                enterState(WorkoutModels.STATE_READY, 0);
                _voice.saySupersetNext(_plan.exercises[partnerIdx]);
                showToast(I18n.str(Rez.Strings.ToastSupersetNext));
                return;
            }

            // End of superset round: check if any exercise in this superset still needs sets
            var nextRoundIdx = findFirstUnfinishedInSuperset(ex.supersetId);
            if (nextRoundIdx >= 0) {
                _pendingSupersetTargetIdx = (nextRoundIdx != _exerciseIdx) ? nextRoundIdx : -1;
                persistCheckpoint();
                var roundTotal = wasWarmup ? ex.warmupSets : ex.targetSets;
                enterState(WorkoutModels.STATE_REST, ex.restSec);
                _voice.sayRestStart(ex.restSec, setNum, roundTotal, wasWarmup);
                return;
            }
            // Otherwise whole superset is done -> fall through to next exercise!
        }

        // --- Standard Progression ---
        _pendingSupersetTargetIdx = -1;
        if (ex.isDone) {
            var nextIdx = findNextUnfinishedExercise(_exerciseIdx);
            if (nextIdx >= 0) {
                _exerciseIdx = nextIdx;
                _transitionToCooldown = false;
                persistCheckpoint();
                if (_plan.transitionRestSec > 0) {
                    enterState(WorkoutModels.STATE_TRANSITION, _plan.transitionRestSec);
                    _voice.sayTransition(getCurrentExercise(), false, _plan.transitionRestSec);
                } else {
                    enterState(WorkoutModels.STATE_READY, 0);
                }
            } else {
                _transitionToCooldown = true;
                persistCheckpoint();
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
            persistCheckpoint();
            var totForVoice = wasWarmup ? ex.warmupSets : ex.targetSets;
            enterState(WorkoutModels.STATE_REST, ex.restSec);
            _voice.sayRestStart(ex.restSec, setNum, totForVoice, wasWarmup);
        }
    }

    private function findNextSupersetPartner(curIdx as Number, curEx as WorkoutModels.PlannedExercise) as Number {
        var total = _plan.exercises.size();
        var curDone = curEx.getTotalCompletedSets();
        for (var offset = 1; offset < total; offset++) {
            var idx = (curIdx + offset) % total;
            var cand = _plan.exercises[idx];
            if (!cand.isDone && cand.supersetId.equals(curEx.supersetId) && cand.getTotalCompletedSets() < curDone) {
                return idx;
            }
        }
        return -1;
    }

    private function findFirstUnfinishedInSuperset(ssId as String) as Number {
        var total = _plan.exercises.size();
        for (var i = 0; i < total; i++) {
            var cand = _plan.exercises[i];
            if (!cand.isDone && cand.supersetId.equals(ssId)) {
                return i;
            }
        }
        return -1;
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
        var ex = getCurrentExercise();
        if (_state == WorkoutModels.STATE_READY) {
            if (ex != null && ex.timed && ex.bodyweight) {
                adjustCurrentTargetSec(5);
            } else {
                adjustWeightSmart(true);
            }
        } else if (_state == WorkoutModels.STATE_ACTIVE_SET && ex != null && !ex.timed) {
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
        var ex = getCurrentExercise();
        if (_state == WorkoutModels.STATE_READY) {
            if (ex != null && ex.timed && ex.bodyweight) {
                adjustCurrentTargetSec(-5);
            } else {
                adjustWeightSmart(false);
            }
        } else if (_state == WorkoutModels.STATE_ACTIVE_SET && ex != null && !ex.timed) {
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
        var stepDisplay = 2.5f;
        if (I18n.isImperial()) {
            var curLb = I18n.kgToDisplay(ex.weightKg);
            stepDisplay = (curLb < 45.0f) ? 2.5f : 5.0f;
            if (!increase && curLb <= 45.0f) {
                stepDisplay = 2.5f;
            }
        } else {
            stepDisplay = (ex.weightKg < 20.0f) ? 1.0f : 2.5f;
            if (!increase && ex.weightKg == 20.0f) {
                stepDisplay = 1.0f;
            }
        }
        adjustCurrentWeightDisplay(increase ? stepDisplay : -stepDisplay);
    }

    // Adjust current weight by delta expressed in active display units (kg or lb)
    public function adjustCurrentWeightDisplay(deltaDisplay as Float) as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        ex.bodyweight = false;
        var nextKg = I18n.adjustWeightKgByDisplayDelta(ex.weightKg, deltaDisplay);
        ex.weightKg = nextKg;
        if (!ex.isInWarmupSet() && nextKg > 0.0f) {
            ex.plannedWeightKg = nextKg;
            _syncService.saveWorkingWeight(ex.id, nextKg);
        }
        showToast(WorkoutModels.formatWeight(ex.weightKg, false));
    }

    public function toggleCurrentBodyweight() as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        ex.bodyweight = !ex.bodyweight;
        if (ex.bodyweight) {
            ex.weightKg = 0.0f;
        }
        showToast(WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight));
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
        showToast(I18n.str(Rez.Strings.SummaryRepsShort) + next.format("%d"));
    }

    // --- Live Workout Editor Commands ---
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
            if (last.isWarmup) {
                if (ex.completedWarmupSets > 0) {
                    ex.completedWarmupSets -= 1;
                }
            } else {
                if (ex.completedSets > 0) {
                    ex.completedSets -= 1;
                }
            }
            ex.isDone = false;
            _exerciseIdx = last.exerciseIndex;
        }

        recalculateTotals();
        _lastSetEditable = false;
        _transitionToCooldown = false;
        _pendingSupersetTargetIdx = -1;
        _repCounter.stopSet();
        persistCheckpoint();
        return true;
    }

    public function deleteLastSet() as Boolean {
        if (!deleteLastSetInternal()) {
            showToast(I18n.str(Rez.Strings.ToastNoSets));
            return false;
        }
        enterState(WorkoutModels.STATE_READY, 0);
        showToast(I18n.str(Rez.Strings.ToastSetDeleted));
        return true;
    }

    public function adjustCurrentTargetSets(delta as Number) as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        var next = ex.targetSets + delta;
        if (next < 1) { next = 1; }
        if (next > 20) { next = 20; }
        ex.targetSets = next;
        ex.isDone = (ex.completedSets >= ex.targetSets);
        showToast(_sSecSets + next.format("%d"));
    }

    public function adjustCurrentTargetReps(delta as Number) as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        if (ex.timed) {
            adjustCurrentTargetSec(delta * 5);
            return;
        }
        var next = ex.targetReps + delta;
        if (next < 1) { next = 1; }
        if (next > 100) { next = 100; }
        ex.targetReps = next;
        showToast(_sGoal + next.format("%d"));
    }

    public function adjustCurrentTargetSec(deltaSec as Number) as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        var next = ex.targetSec + deltaSec;
        if (next < 10) { next = 10; }
        if (next > 600) { next = 600; }
        ex.targetSec = next;
        showToast(_sGoal + WorkoutModels.formatDuration(next));
    }

    public function adjustCurrentRestSec(deltaSec as Number) as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        var next = ex.restSec + deltaSec;
        if (next < 15) { next = 15; }
        if (next > 600) { next = 600; }
        ex.restSec = next;
        if (_state == WorkoutModels.STATE_REST) {
            _phaseTargetSec = next;
            _warn10Fired = ((_phaseTargetSec - _phaseSec) <= 10);
            _zeroFired = ((_phaseTargetSec - _phaseSec) <= 0);
            _lastCountdownVibeSec = -1;
        }
        showToast(_sSecRest + WorkoutModels.formatDuration(next));
    }

    public function toggleCurrentUnilateral() as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        ex.unilateral = !ex.unilateral;
        showToast(ex.unilateral ? I18n.str(Rez.Strings.StateOn) : I18n.str(Rez.Strings.StateOff));
    }

    public function toggleCurrentTimed() as Void {
        var ex = getCurrentExercise();
        if (ex == null) {
            return;
        }
        ex.timed = !ex.timed;
        if (ex.timed && ex.targetSec <= 0) {
            ex.targetSec = 45;
        }
        showToast(ex.timed ? WorkoutModels.formatDuration(ex.targetSec) : I18n.str(Rez.Strings.StateOff));
    }

    public function editCompletedSetReps(setIdx as Number, delta as Number) as Void {
        if (setIdx < 0 || setIdx >= _completedSets.size()) {
            return;
        }
        var s = _completedSets[setIdx];
        var next = s.reps + delta;
        if (next < 0) { next = 0; }
        s.reps = next;
        recalculateTotals();
        WatchUi.requestUpdate();
    }

    public function editCompletedSetWeightDisplay(setIdx as Number, deltaDisplay as Float) as Void {
        if (setIdx < 0 || setIdx >= _completedSets.size()) {
            return;
        }
        var s = _completedSets[setIdx];
        s.bodyweight = false;
        s.weightKg = I18n.adjustWeightKgByDisplayDelta(s.weightKg, deltaDisplay);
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
            if (removed.isWarmup) {
                if (ex.completedWarmupSets > 0) { ex.completedWarmupSets -= 1; }
            } else {
                if (ex.completedSets > 0) { ex.completedSets -= 1; }
            }
            ex.isDone = (ex.completedSets >= ex.targetSets);
        }
        recalculateTotals();
        persistCheckpoint();
        showToast(I18n.str(Rez.Strings.ToastSetDeleted));
    }

    public function removeCurrentExerciseFromPlan() as Void {
        var cur = getCurrentExercise();
        if (cur == null) {
            return;
        }
        _repCounter.stopSet();
        cur.isDone = true;
        _pendingSupersetTargetIdx = -1;
        var nextIdx = findNextUnfinishedExercise(_exerciseIdx);
        if (nextIdx >= 0) {
            _exerciseIdx = nextIdx;
            persistCheckpoint();
            enterState(WorkoutModels.STATE_READY, 0);
            showToast(I18n.str(Rez.Strings.ToastExSkipped));
        } else if (_plan.cooldownSec > 0) {
            persistCheckpoint();
            enterState(WorkoutModels.STATE_COOLDOWN, _plan.cooldownSec);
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
        _pendingSupersetTargetIdx = -1;
        persistCheckpoint();
        enterState(WorkoutModels.STATE_READY, 0);
        showToast(_plan.exercises[index].name);
    }

    public function addAndSwitchMachine(machine as WorkoutModels.MachineDef) as Void {
        _repCounter.stopSet();
        var ex = _syncService.buildExerciseFromMachine(machine, 3, 12, _syncService.getBundle().defaultRestSec);
        _plan.exercises.add(ex);
        _exerciseIdx = _plan.exercises.size() - 1;
        _transitionToCooldown = false;
        _lastSetEditable = false;
        _pendingSupersetTargetIdx = -1;
        persistCheckpoint();
        enterState(WorkoutModels.STATE_READY, 0);
        showToast("+ " + ex.name);
    }

    public function saveCurrentPlanAsTemplate() as Void {
        _syncService.savePlanLocally(_plan);
        showToast(I18n.str(Rez.Strings.ToastSavedTemplate));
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
            removeCurrentExerciseFromPlan();
        }
    }

    public function toggleRestMode() as Void {
        _restMode = (_restMode == WorkoutModels.REST_MODE_COUNTDOWN)
            ? WorkoutModels.REST_MODE_FREE
            : WorkoutModels.REST_MODE_COUNTDOWN;
        _syncService.setConfiguredRestMode(_restMode);
        showToast((_restMode == WorkoutModels.REST_MODE_COUNTDOWN)
            ? I18n.str(Rez.Strings.MenuRestCountdown)
            : I18n.str(Rez.Strings.MenuRestFree));
    }

    public function toggleAutoRep() as Void {
        var next = !_repCounter.isEnabled();
        _repCounter.setEnabled(next);
        _syncService.setAutoRepEnabled(next);
        showToast(next ? I18n.str(Rez.Strings.MenuAutoOn) : I18n.str(Rez.Strings.MenuAutoOff));
    }

    public function toggleAutoStartMotion() as Void {
        _autoStartMotion = !_autoStartMotion;
        _syncService.setAutoStartMotionEnabled(_autoStartMotion);
        updateMotionWatcher();
        showToast(_autoStartMotion ? I18n.str(Rez.Strings.StateOn) : I18n.str(Rez.Strings.StateOff));
    }

    // --- Full-Day Workout Timeline Navigation ---
    public function openOrScrollTimeline(delta as Number) as Void {
        var items = buildTimelineItems();
        var total = items.size();
        if (total == 0) {
            return;
        }
        _timelineIdleTicks = 0;
        if (!_timelineOpen) {
            _timelineOpen = true;
            _timelineScrollIdx = findCurrentTimelineIndex(items);
        } else {
            var nextIdx = _timelineScrollIdx + delta;
            if (nextIdx < 0) { nextIdx = 0; }
            if (nextIdx >= total) { nextIdx = total - 1; }
            _timelineScrollIdx = nextIdx;
        }
        WatchUi.requestUpdate();
    }

    public function closeTimeline() as Void {
        if (!_timelineOpen) {
            return;
        }
        _timelineOpen = false;
        _timelineIdleTicks = 0;
        WatchUi.requestUpdate();
    }

    public function buildTimelineItems() as Array<Dictionary> {
        var items = [] as Array<Dictionary>;

        if (_plan.warmupSec > 0) {
            var wuStatus = (_state == WorkoutModels.STATE_WARMUP) ? 1 : 0;
            items.add({
                "label" => _sWarmup,
                "meta" => (_plan.warmupSec / 60).format("%d") + _sMinShort,
                "status" => wuStatus
            });
        }

        for (var i = 0; i < _plan.exercises.size(); i++) {
            var ex = _plan.exercises[i];
            var st = 2; // upcoming
            var meta = ex.timed
                ? (ex.targetSets.format("%d") + "x" + ex.targetSec.format("%d") + _sSecShort)
                : (ex.targetSets.format("%d") + "x" + ex.targetReps.format("%d"));

            if (ex.isDone) {
                st = 0; // done
                meta = ex.completedSets.format("%d") + "/" + ex.targetSets.format("%d");
            } else if (i == _exerciseIdx && _state != WorkoutModels.STATE_WARMUP && _state != WorkoutModels.STATE_COOLDOWN && !_transitionToCooldown) {
                st = 1; // current
                var curDone = ex.isInWarmupSet() ? ex.completedWarmupSets : ex.completedSets;
                var curTot = ex.isInWarmupSet() ? ex.warmupSets : ex.targetSets;
                meta = (curDone + 1).format("%d") + "/" + curTot.format("%d");
                if (_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION) {
                    meta = curDone.format("%d") + "/" + curTot.format("%d");
                }
            }

            items.add({
                "label" => ex.name,
                "meta" => meta,
                "status" => st
            });
        }

        if (_plan.cooldownSec > 0) {
            var cdStatus = (_state == WorkoutModels.STATE_COOLDOWN || _transitionToCooldown) ? 1 : 2;
            items.add({
                "label" => _sCooldown,
                "meta" => (_plan.cooldownSec / 60).format("%d") + _sMinShort,
                "status" => cdStatus
            });
        }

        return items;
    }

    private function findCurrentTimelineIndex(items as Array<Dictionary>) as Number {
        for (var i = 0; i < items.size(); i++) {
            if (WorkoutModels.parseNum(items[i], "status", 2) == 1) {
                return i;
            }
        }
        return 0;
    }

    public function toggleVoicePrompts() as Void {
        var next = !_voice.isEnabled();
        _voice.setEnabled(next);
        _syncService.setVoicePromptsEnabled(next);
        showToast(next ? I18n.str(Rez.Strings.MenuVoiceOn) : I18n.str(Rez.Strings.MenuVoiceOff));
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
        _syncService.clearCheckpoint();
        AdaptiveCoach.recordWorkoutOutcome(_plan, _completedSets);
        _syncService.enqueueWorkoutLog(
            _plan,
            _startedAtSec,
            _totalWorkoutSec,
            _completedSets,
            _totalReps,
            _totalVolumeKg
        );
    }

    public function finalizeDiscard() as Void {
        stopTimers();
        _fitRecorder.discardSession();
        _syncService.clearCheckpoint();
    }

    private function recalculateTotals() as Void {
        var reps = 0;
        var vol = 0.0f;
        var n = _completedSets.size();
        for (var i = 0; i < n; i++) {
            var s = _completedSets[i];
            if (!s.isWarmup && !s.timed) {
                reps += s.reps;
            }
            vol += s.getVolume();
        }
        _totalReps = reps;
        _totalVolumeKg = vol;
    }

    // --- Vibration Helpers (Distinct Start + 4-Sec Countdown Only) ---
    private function vibrateStart() as Void {
        _startVibeCount += 1;
        if (Attention has :vibrate) {
            Attention.vibrate([
                new Attention.VibeProfile(100, 180),
                new Attention.VibeProfile(0, 90),
                new Attention.VibeProfile(100, 320)
            ]);
        }
    }

    private function vibrateCountdownTick(secRemaining as Number) as Void {
        _countdownVibeCount += 1;
        var duty = 70;
        var dur = 110;
        if (secRemaining == 3) {
            duty = 80;
            dur = 110;
        } else if (secRemaining == 2) {
            duty = 90;
            dur = 120;
        } else if (secRemaining <= 1) {
            duty = 100;
            dur = 140;
        }
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(duty, dur)]);
        }
    }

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

    // --- Sensor & Theme Helpers ---
    private function getCurrentHeartRateBpm() as Number {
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
            return hr as Number;
        }
        return 0;
    }

    private function getHeartRateText() as String {
        var hr = getCurrentHeartRateBpm();
        if (hr > 0) {
            return "HR " + hr.format("%d");
        }
        return "HR --";
    }

    private function getClockText() as String {
        var ct = System.getClockTime();
        return ct.hour.format("%02d") + ":" + ct.min.format("%02d");
    }

    private function getAccentColor() as Number {
        var ex = getCurrentExercise();
        if (_state == WorkoutModels.STATE_ACTIVE_SET) {
            if (ex != null && ex.timed && _phaseTargetSec > 0 && _phaseSec > _phaseTargetSec) {
                return COL_OVERTIME;
            }
            if (ex != null && ex.isInWarmupSet()) {
                return COL_WARMUP_SET;
            }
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
        if (ex != null && ex.isInWarmupSet()) {
            return COL_WARMUP_SET;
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

        if (_timelineOpen) {
            drawTimelineScreen(dc);
            return;
        }

        if (_isPaused) {
            drawPausedScreen(dc);
            return;
        }

        var accent = getAccentColor();
        var ex = getCurrentExercise();

        // 1. Perimeter Ring
        drawPerimeterRing(dc, ex, accent);

        // 2. ZONE 1: Total Workout Time + Exercise Progress + Live HR
        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            _cx,
            _yTotal,
            Graphics.FONT_TINY,
            _sTotal + WorkoutModels.formatDuration(_totalWorkoutSec),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        var leftMeta = "";
        if (_state == WorkoutModels.STATE_WARMUP) {
            leftMeta = _sWarmup;
        } else if (_state == WorkoutModels.STATE_COOLDOWN) {
            leftMeta = _sCooldown;
        } else {
            var totalEx = _plan.exercises.size();
            leftMeta = _sEx + (_exerciseIdx + 1).format("%d") + "/" + totalEx.format("%d");
        }

        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx - ((_w * 20) / 100), _yMeta, Graphics.FONT_XTINY, leftMeta, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_HR, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx + ((_w * 20) / 100), _yMeta, Graphics.FONT_XTINY, getHeartRateText(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 36) / 100), _yDiv1, _cx + ((_w * 36) / 100), _yDiv1);

        // 3. ZONE 2: Exercise Title + Set/Warmup/Superset Badge
        drawTitleAndSetBadge(dc, ex, accent);

        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 43) / 100), _yDiv2, _cx + ((_w * 43) / 100), _yDiv2);

        // 4. ZONE 3: Primary Focal Hero
        drawPrimaryHero(dc, ex, accent);

        dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 40) / 100), _yDiv3, _cx + ((_w * 40) / 100), _yDiv3);

        // 5. ZONE 4: Persistent Secondary Timers & Context Bar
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
        var ringR = _r - _ringInset;
        dc.setPenWidth(_ringPen);

        // Timed active set uses countdown arc on perimeter ring
        if (_state == WorkoutModels.STATE_ACTIVE_SET && ex != null && ex.timed && _phaseTargetSec > 0) {
            dc.setColor(0x222222, Graphics.COLOR_TRANSPARENT);
            dc.drawCircle(_cx, _cy, ringR);
            var remT = _phaseTargetSec - _phaseSec;
            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            if (remT <= 0) {
                dc.drawCircle(_cx, _cy, ringR);
            } else {
                var sweepT = (remT * 360) / _phaseTargetSec;
                if (sweepT >= 359) {
                    dc.drawCircle(_cx, _cy, ringR);
                } else if (sweepT > 2) {
                    dc.drawArc(_cx, _cy, ringR, Graphics.ARC_CLOCKWISE, 90, (90 - sweepT + 360) % 360);
                }
            }
            dc.setPenWidth(1);
            return;
        }

        // For rep-based Ready / Active states: segmented arc (warmup sets + working sets)
        if ((_state == WorkoutModels.STATE_READY || _state == WorkoutModels.STATE_ACTIVE_SET) && ex != null && ex.getTotalPlannedSets() > 0) {
            var total = ex.getTotalPlannedSets();
            var segDeg = 360 / total;
            var gap = (total > 8) ? 3 : 5;
            var currentIdx = ex.getTotalCompletedSets();

            for (var i = 0; i < total; i++) {
                var startDeg = (90 - (i * segDeg) - gap + 360) % 360;
                var endDeg = (90 - ((i + 1) * segDeg) + gap + 360) % 360;
                var isWuSeg = (i < ex.warmupSets);

                if (i < currentIdx) {
                    dc.setColor(isWuSeg ? COL_REST : COL_ACTIVE, Graphics.COLOR_TRANSPARENT);
                } else if (i == currentIdx) {
                    dc.setColor((_state == WorkoutModels.STATE_ACTIVE_SET) ? Graphics.COLOR_WHITE : (isWuSeg ? COL_WARMUP_SET : COL_TRANS), Graphics.COLOR_TRANSPARENT);
                } else {
                    dc.setColor(0x2A2A2A, Graphics.COLOR_TRANSPARENT);
                }
                dc.drawArc(_cx, _cy, ringR, Graphics.ARC_CLOCKWISE, startDeg, endDeg);
            }
            dc.setPenWidth(1);
            return;
        }

        // Rest / Transition / Warm-up / Cool-down: smooth arc
        dc.setColor(0x222222, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_cx, _cy, ringR);

        if (_restMode == WorkoutModels.REST_MODE_FREE && (_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION)) {
            var modSec = _phaseSec % 60;
            if (modSec > 0) {
                var sweep = (modSec * 360) / 60;
                dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(_cx, _cy, ringR, Graphics.ARC_CLOCKWISE, 90, (90 - sweep + 360) % 360);
            }
        } else if (_phaseTargetSec > 0) {
            var rem = _phaseTargetSec - _phaseSec;
            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            if (rem <= 0) {
                dc.drawCircle(_cx, _cy, ringR);
            } else {
                var sweepRem = (rem * 360) / _phaseTargetSec;
                if (sweepRem >= 359) {
                    dc.drawCircle(_cx, _cy, ringR);
                } else if (sweepRem > 2) {
                    dc.drawArc(_cx, _cy, ringR, Graphics.ARC_CLOCKWISE, 90, (90 - sweepRem + 360) % 360);
                }
            }
        }
        dc.setPenWidth(1);
    }

    private function drawTitleAndSetBadge(dc as Graphics.Dc, ex as WorkoutModels.PlannedExercise?, accent as Number) as Void {
        var titleStr = "";
        var badgeStr = "";

        if (_state == WorkoutModels.STATE_WARMUP) {
            titleStr = _sCardioTitle;
            badgeStr = _sWarmup + " · " + (_plan.warmupSec / 60).format("%d") + _sMinShort;
        } else if (_state == WorkoutModels.STATE_COOLDOWN) {
            titleStr = _sCardioTitle;
            badgeStr = _sCooldown + " · " + (_plan.cooldownSec / 60).format("%d") + _sMinShort;
        } else if (_state == WorkoutModels.STATE_TRANSITION) {
            if (_transitionToCooldown) {
                titleStr = _sNextCooldown;
                badgeStr = _sTransCooldown;
            } else if (ex != null) {
                titleStr = "-> " + ex.name;
                var planSpec = ex.timed
                    ? (ex.targetSets.format("%d") + "x" + ex.targetSec.format("%d") + _sSecShort)
                    : (ex.targetSets.format("%d") + "x" + ex.targetReps.format("%d"));
                badgeStr = _sTrans + " · " + planSpec + " · " + WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight);
            }
        } else if (ex != null) {
            titleStr = ex.name;
            if (ex.unilateral && _state == WorkoutModels.STATE_ACTIVE_SET) {
                titleStr = ex.name + " [" + _unilateralSide.format("%d") + "/2]";
            }

            var ssPrefix = ex.hasSuperset() ? ("SS " + ex.supersetId + " · ") : "";
            var isWu = ex.isInWarmupSet();
            var lblPrefix = isWu ? _sWarmupSet : _sSet;
            var curDone = isWu ? ex.completedWarmupSets : ex.completedSets;
            var curTot = isWu ? ex.warmupSets : ex.targetSets;

            if (_state == WorkoutModels.STATE_READY) {
                badgeStr = ssPrefix + lblPrefix + (curDone + 1).format("%d") + "/" + curTot.format("%d") + " · " + _sReady;
            } else if (_state == WorkoutModels.STATE_ACTIVE_SET) {
                badgeStr = ssPrefix + lblPrefix + (curDone + 1).format("%d") + "/" + curTot.format("%d") + " · " + _sWork;
            } else if (_state == WorkoutModels.STATE_REST) {
                if (_pendingSupersetTargetIdx >= 0 && _pendingSupersetTargetIdx < _plan.exercises.size()) {
                    var nextEx = _plan.exercises[_pendingSupersetTargetIdx];
                    badgeStr = ssPrefix + _sRest + " -> " + nextEx.name;
                } else {
                    badgeStr = ssPrefix + _sRest + " · " + _sAfter + curDone.format("%d") + "/" + curTot.format("%d");
                }
            }
        }

        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yTitle, Graphics.FONT_SMALL, fitTitle(dc, titleStr), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _ySetPill, Graphics.FONT_XTINY, fitTitle(dc, badgeStr), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawPrimaryHero(dc as Graphics.Dc, ex as WorkoutModels.PlannedExercise?, accent as Number) as Void {
        if (_state == WorkoutModels.STATE_ACTIVE_SET && ex != null) {
            // Timed exercise hero: large countdown timer with overtime
            if (ex.timed) {
                var remSet = _phaseTargetSec - _phaseSec;
                var isOverSet = (remSet < 0);
                var tDigits = isOverSet ? WorkoutModels.formatDuration(-remSet) : WorkoutModels.formatDuration(remSet);
                drawHeroTimer(dc, tDigits, isOverSet, accent);
                dc.setColor(isOverSet ? COL_OVERTIME : COL_MUTED, Graphics.COLOR_TRANSPARENT);
                dc.drawText(_cx, _yHeroSub, Graphics.FONT_XTINY, isOverSet ? _sHoldOver : _sHoldLeft, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                return;
            }

            // Standard rep exercise dual-column hero
            var leftX = _cx - ((_w * 23) / 100);
            var rightX = _cx + ((_w * 23) / 100);

            dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(_cx, _yDiv2 + 5, _cx, _yDiv3 - 5);

            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            dc.drawText(leftX, _yHero, Graphics.FONT_NUMBER_MILD, WorkoutModels.formatDuration(_phaseSec), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(leftX, _yHeroSub, Graphics.FONT_XTINY, _sSetTime, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            var curReps = _repCounter.getReps();
            var repStr = curReps.format("%d") + "/" + ex.targetReps.format("%d");
            dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(rightX, _yHero, Graphics.FONT_LARGE, repStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(rightX, _yHeroSub, Graphics.FONT_XTINY, _repCounter.isEnabled() ? _sAutoReps : _sRepsTarget, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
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

            if (_lastSetEditable && _completedSets.size() > 0) {
                var last = _completedSets[_completedSets.size() - 1];
                dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
                dc.drawText(
                    _cx,
                    _yHeroSub,
                    Graphics.FONT_XTINY,
                    _sUpDnReps + last.reps.format("%d") + " · " + WorkoutModels.formatWeight(last.weightKg, last.bodyweight),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
                );
            } else {
                dc.setColor(isOvertime ? COL_OVERTIME : COL_MUTED, Graphics.COLOR_TRANSPARENT);
                var subMode = isOvertime
                    ? _sRestOver
                    : ((_restMode == WorkoutModels.REST_MODE_FREE) ? _sRestFree : _sRestLeft);
                dc.drawText(_cx, _yHeroSub, Graphics.FONT_XTINY, subMode, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
            return;
        }

        if (_state == WorkoutModels.STATE_READY && ex != null) {
            dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
            var heroTxt = (ex.timed && ex.bodyweight)
                ? WorkoutModels.formatDuration(ex.targetSec)
                : WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight);
            dc.drawText(_cx, _yHero, Graphics.FONT_LARGE, heroTxt, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            var targetLine = ex.timed
                ? (_sGoal + WorkoutModels.formatDuration(ex.targetSec))
                : (_sGoal + ex.targetReps.format("%d") + _sRepsUnit);
            if (ex.unilateral) {
                targetLine = targetLine + _sTwoArms;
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
            dc.drawText(_cx, _yHeroSub, Graphics.FONT_XTINY, _sElapsed + WorkoutModels.formatDuration(_phaseSec), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    private function drawHeroTimer(dc as Graphics.Dc, digits as String, isOvertime as Boolean, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (!isOvertime) {
            dc.drawText(_cx, _yHero, Graphics.FONT_NUMBER_MEDIUM, digits, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var numW = dc.getTextWidthInPixels(digits, Graphics.FONT_NUMBER_MEDIUM);
        var shiftX = _cx + _plusShift;
        dc.drawText(shiftX, _yHero, Graphics.FONT_NUMBER_MEDIUM, digits, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(shiftX - (numW / 2) - _plusGap, _yHero, Graphics.FONT_LARGE, "+", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawSecondaryBar(dc as Graphics.Dc, ex as WorkoutModels.PlannedExercise?) as Void {
        var text = "";

        if (_state == WorkoutModels.STATE_ACTIVE_SET && ex != null) {
            var restStr = (_lastRestDurationSec > 0) ? WorkoutModels.formatDuration(_lastRestDurationSec) : "--:--";
            text = WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight) + "  |  " + _sSecRest + restStr;
        } else if (_state == WorkoutModels.STATE_REST && ex != null) {
            text = _sSecSet + WorkoutModels.formatDuration(_lastSetDurationSec) + "  |  " + _sSecRest + WorkoutModels.formatDuration(_phaseSec);
        } else if (_state == WorkoutModels.STATE_TRANSITION) {
            if (_lastSetDurationSec > 0) {
                text = _sSecPrev + WorkoutModels.formatDuration(_lastSetDurationSec) + " | " + _sSecRest + WorkoutModels.formatDuration(_phaseSec);
            } else {
                text = _sSecRest + WorkoutModels.formatDuration(_phaseSec) + " | " + _sSecPlan + WorkoutModels.formatDuration(_phaseTargetSec);
            }
        } else if (_state == WorkoutModels.STATE_READY && ex != null) {
            var lastS = (_lastSetDurationSec > 0) ? WorkoutModels.formatDuration(_lastSetDurationSec) : "--:--";
            text = _sSecRest + WorkoutModels.formatDuration(ex.restSec) + "  |  " + _sSecPrev + lastS;
        } else if (_state == WorkoutModels.STATE_WARMUP) {
            if (ex != null) {
                text = _sSecNext + ex.name;
            }
        } else if (_state == WorkoutModels.STATE_COOLDOWN) {
            text = _sSecSets + _completedSets.size().format("%d") + "  |  " + WorkoutModels.formatVolume(_totalVolumeKg);
        }

        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _ySecondary, Graphics.FONT_XTINY, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawPausedScreen(dc as Graphics.Dc) as Void {
        var ringR = _r - _ringInset;
        dc.setPenWidth(_ringPen + 1);
        dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_cx, _cy, ringR);
        dc.setPenWidth(1);

        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yTotal, Graphics.FONT_TINY, _sTotal + WorkoutModels.formatDuration(_totalWorkoutSec), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx - ((_w * 20) / 100), _yMeta, Graphics.FONT_XTINY, _sPausedBadge, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(COL_HR, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx + ((_w * 20) / 100), _yMeta, Graphics.FONT_XTINY, getHeartRateText(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 36) / 100), _yDiv1, _cx + ((_w * 36) / 100), _yDiv1);

        var ex = getCurrentExercise();
        var ctxTitle = _plan.title;
        var ctxSub = _sTimersStopped;
        if (_state == WorkoutModels.STATE_WARMUP) {
            ctxTitle = _sWarmup;
        } else if (_state == WorkoutModels.STATE_COOLDOWN) {
            ctxTitle = _sCooldown;
        } else if (ex != null) {
            ctxTitle = ex.name;
            var setNum = ex.completedSets + 1;
            if (setNum > ex.targetSets) { setNum = ex.targetSets; }
            ctxSub = _sSet + setNum.format("%d") + "/" + ex.targetSets.format("%d") + " · " + WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight);
        }

        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yTitle, Graphics.FONT_SMALL, fitTitle(dc, ctxTitle), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _ySetPill, Graphics.FONT_XTINY, _sPausedBanner, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 43) / 100), _yDiv2, _cx + ((_w * 43) / 100), _yDiv2);

        dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yHero, Graphics.FONT_NUMBER_MEDIUM, WorkoutModels.formatDuration(_pauseElapsedSec), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yHeroSub, Graphics.FONT_XTINY, ctxSub, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 40) / 100), _yDiv3, _cx + ((_w * 40) / 100), _yDiv3);

        dc.setColor(COL_ACTIVE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _ySecondary, Graphics.FONT_TINY, _sStartResume, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yHint, Graphics.FONT_XTINY, _sBackMenuDiscard, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yFooter, Graphics.FONT_XTINY, getClockText(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawHintLine(dc as Graphics.Dc) as Void {
        var hint = _sHintMenu;
        if (_state == WorkoutModels.STATE_ACTIVE_SET) {
            hint = _sHintActive;
        } else if (_state == WorkoutModels.STATE_REST) {
            hint = _sHintRest;
        } else if (_state == WorkoutModels.STATE_READY) {
            hint = _sHintReady;
        }

        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yHint, Graphics.FONT_XTINY, hint, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // =========================================================================
    // FULL-DAY WORKOUT TIMELINE OVERLAY (UP / DOWN ANYWHERE IN WORKOUT)
    // =========================================================================
    private function fitTextToWidth(dc as Graphics.Dc, raw as String, font as Graphics.FontType, maxW as Number) as String {
        if (dc.getTextWidthInPixels(raw, font) <= maxW) {
            return raw;
        }
        var cut = raw;
        while (cut.length() > 3 && dc.getTextWidthInPixels(cut + ".", font) > maxW) {
            var sub = cut.substring(0, cut.length() - 1);
            if (sub == null) {
                break;
            }
            cut = sub;
        }
        return cut + ".";
    }

    private function drawTimelineScreen(dc as Graphics.Dc) as Void {
        var accent = getAccentColor();
        var items = buildTimelineItems();
        var total = items.size();

        // Subtle perimeter ring
        var ringR = _r - _ringInset;
        dc.setPenWidth(3);
        dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_cx, _cy, ringR);
        dc.setPenWidth(1);

        // Header: Title + live session/phase timer
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yTotal, Graphics.FONT_XTINY, _sTimelineTitle, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var timerSummary = _sTotal + WorkoutModels.formatDuration(_totalWorkoutSec);
        if ((_state == WorkoutModels.STATE_REST || _state == WorkoutModels.STATE_TRANSITION) && _restMode == WorkoutModels.REST_MODE_COUNTDOWN && _phaseTargetSec > 0) {
            var rem = _phaseTargetSec - _phaseSec;
            timerSummary = _sRest + " " + WorkoutModels.formatDuration((rem >= 0) ? rem : -rem);
        } else if (_state == WorkoutModels.STATE_ACTIVE_SET) {
            timerSummary = _sWork + " " + WorkoutModels.formatDuration(_phaseSec);
        }
        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yMeta, Graphics.FONT_XTINY, timerSummary, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - ((_w * 34) / 100), _yDiv1, _cx + ((_w * 34) / 100), _yDiv1);

        if (total == 0) {
            return;
        }

        // Clamp scroll index & compute 5-row centered window
        if (_timelineScrollIdx < 0) { _timelineScrollIdx = 0; }
        if (_timelineScrollIdx >= total) { _timelineScrollIdx = total - 1; }

        var maxRows = 5;
        var visibleCount = (total < maxRows) ? total : maxRows;
        var startIdx = _timelineScrollIdx - (visibleCount / 2);
        if (startIdx < 0) { startIdx = 0; }
        if (startIdx + visibleCount > total) {
            startIdx = total - visibleCount;
            if (startIdx < 0) { startIdx = 0; }
        }

        var listTop = (_h * 27) / 100;
        var listBottom = (_h * 77) / 100;
        var rowH = (listBottom - listTop) / maxRows;
        var padOffset = ((maxRows - visibleCount) * rowH) / 2;

        // Top scroll arrow
        if (startIdx > 0) {
            dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, listTop - 5, Graphics.FONT_XTINY, "^", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        for (var slot = 0; slot < visibleCount; slot++) {
            var idx = startIdx + slot;
            var item = items[idx];
            var label = WorkoutModels.parseStr(item, "label", "");
            var meta = WorkoutModels.parseStr(item, "meta", "");
            var st = WorkoutModels.parseNum(item, "status", 2);
            var rowY = listTop + padOffset + (slot * rowH) + (rowH / 2);

            // Narrow horizontal margins near top/bottom of circular screen
            var dy = rowY - _cy;
            if (dy < 0) { dy = -dy; }
            var insetPct = (dy > ((_h * 22) / 100)) ? 14 : 9;
            var leftX = (_w * insetPct) / 100;
            var rightX = _w - leftX;

            if (st == 1) {
                // CURRENT: highlighted pill + bold white text
                var pillH = rowH - 2;
                dc.setColor(COL_TIMELINE_CUR_BG, Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(leftX - 4, rowY - (pillH / 2), (rightX - leftX) + 8, pillH, 6);
                dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(leftX - 2, rowY - (pillH / 2) + 3, 3, pillH - 6);

                var metaW = dc.getTextWidthInPixels(meta, Graphics.FONT_XTINY);
                var availW = (rightX - leftX) - metaW - 14;
                if (availW < 40) { availW = 40; }
                var curTxt = "> " + fitTextToWidth(dc, label, Graphics.FONT_TINY, availW);

                dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
                // Crisp double-draw bold effect on MIP/AMOLED
                dc.drawText(leftX + 5, rowY, Graphics.FONT_TINY, curTxt, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                dc.drawText(leftX + 6, rowY, Graphics.FONT_TINY, curTxt, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

                dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
                dc.drawText(rightX - 2, rowY, Graphics.FONT_XTINY, meta, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
                dc.drawText(rightX - 1, rowY, Graphics.FONT_XTINY, meta, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            } else if (st == 0) {
                // DONE (top): grey muted text with checkmark prefix
                var metaW0 = dc.getTextWidthInPixels(meta, Graphics.FONT_XTINY);
                var availW0 = (rightX - leftX) - metaW0 - 10;
                if (availW0 < 40) { availW0 = 40; }
                var doneTxt = "v " + fitTextToWidth(dc, label, Graphics.FONT_XTINY, availW0);

                dc.setColor(COL_TIMELINE_DONE, Graphics.COLOR_TRANSPARENT);
                dc.drawText(leftX + 2, rowY, Graphics.FONT_XTINY, doneTxt, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                dc.drawText(rightX - 2, rowY, Graphics.FONT_XTINY, meta, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            } else {
                // UPCOMING (bottom): regular plain light text
                var metaW2 = dc.getTextWidthInPixels(meta, Graphics.FONT_XTINY);
                var availW2 = (rightX - leftX) - metaW2 - 10;
                if (availW2 < 40) { availW2 = 40; }
                var remTxt = "· " + fitTextToWidth(dc, label, Graphics.FONT_XTINY, availW2);

                dc.setColor(COL_TIMELINE_REM, Graphics.COLOR_TRANSPARENT);
                dc.drawText(leftX + 2, rowY, Graphics.FONT_XTINY, remTxt, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
                dc.drawText(rightX - 2, rowY, Graphics.FONT_XTINY, meta, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }

        // Bottom scroll arrow
        if ((startIdx + visibleCount) < total) {
            dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, listBottom + 5, Graphics.FONT_XTINY, "v", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Footer hint + position
        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, _yHint + 4, Graphics.FONT_XTINY, _sTimelineHint, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            _cx,
            _yFooter,
            Graphics.FONT_XTINY,
            (_timelineScrollIdx + 1).format("%d") + "/" + total.format("%d"),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }
}