import Toybox.Lang;
import Toybox.Math;
import Toybox.Sensor;
import Toybox.System;

class RepCounter {

    // Tuning constants for gym strength movements at 25 Hz (values in milli-g)
    private const LPF_ALPHA = 0.25f;
    private const BASELINE_ALPHA = 0.04f;
    private const PEAK_HIGH_MG = 240.0f;
    private const PEAK_LOW_MG = 40.0f;
    private const COOLDOWN_MS = 800;

    // Motion auto-start detector tuning (conservative to avoid gym false positives)
    private const MOTION_START_THRESHOLD_MG = 220.0f;
    private const MOTION_ACTIVE_SAMPLES_MIN = 4;
    private const MOTION_CONSECUTIVE_BATCHES = 2;
    private const MOTION_GRACE_MS = 2000;

    private var _active as Boolean = false;
    private var _enabled as Boolean = true;
    private var _repCount as Number = 0;
    private var _autoCounted as Number = 0;

    private var _filteredMag as Float = 1000.0f;
    private var _baselineMag as Float = 1000.0f;
    private var _initialized as Boolean = false;
    private var _inPeak as Boolean = false;
    private var _lastRepTimeMs as Number = 0;
    private var _sampleRate as Number = 25;

    private var _watchingMotion as Boolean = false;
    private var _motionWatchStartMs as Number = 0;
    private var _motionStreakBatches as Number = 0;

    private var _onRepCallback as (Method() as Void)?;
    private var _onMotionStartCallback as (Method(backdateSec as Number) as Void)?;

    public function initialize(enabled as Boolean, onRepCb as (Method() as Void)?) {
        _enabled = enabled;
        _onRepCallback = onRepCb;
    }

    public function setEnabled(enabled as Boolean) as Void {
        _enabled = enabled;
        if (!_enabled && _active) {
            stopListeningOnly();
        }
    }

    public function isEnabled() as Boolean {
        return _enabled;
    }

    public function getReps() as Number {
        return _repCount;
    }

    public function getAutoCountedReps() as Number {
        return _autoCounted;
    }

    public function adjustReps(delta as Number) as Void {
        var next = _repCount + delta;
        if (next < 0) {
            next = 0;
        }
        _repCount = next;
    }

    public function startSet() as Void {
        _watchingMotion = false;
        _motionStreakBatches = 0;
        _repCount = 0;
        _autoCounted = 0;
        _filteredMag = 1000.0f;
        _baselineMag = 1000.0f;
        _initialized = false;
        _inPeak = false;
        _lastRepTimeMs = System.getTimer();
        _active = true;

        if (!_enabled) {
            stopListeningOnly();
            return;
        }

        registerAccelListener();
    }

    public function startMotionWatch(
        onMotionCb as (Method(backdateSec as Number) as Void)?
    ) as Void {
        _active = false;
        _onMotionStartCallback = onMotionCb;
        _filteredMag = 1000.0f;
        _baselineMag = 1000.0f;
        _initialized = false;
        _motionStreakBatches = 0;
        _motionWatchStartMs = System.getTimer();
        _watchingMotion = true;

        registerAccelListener();
    }

    public function stopMotionWatch() as Void {
        if (!_watchingMotion) {
            return;
        }
        _watchingMotion = false;
        _motionStreakBatches = 0;
        if (!_active) {
            stopListeningOnly();
        }
    }

    public function isWatchingMotion() as Boolean {
        return _watchingMotion;
    }

    private function registerAccelListener() as Void {
        if (Sensor has :registerSensorDataListener) {
            var maxRate = Sensor.getMaxSampleRate();
            _sampleRate = (maxRate < 25) ? maxRate : 25;
            if (_sampleRate <= 0) {
                _sampleRate = 25;
            }

            var options = {
                :period => 1,
                :accelerometer => {
                    :enabled => true,
                    :sampleRate => _sampleRate
                }
            } as {
                :period as Number,
                :accelerometer as {
                    :enabled as Boolean,
                    :sampleRate as Number
                }
            };

            try {
                Sensor.registerSensorDataListener(method(:onSensorData), options);
            } catch (ex) {
                // Gracefully degrade to manual control if accelerometer fails
            }
        }
    }

    public function stopSet() as Void {
        _active = false;
        _watchingMotion = false;
        _motionStreakBatches = 0;
        stopListeningOnly();
    }

    private function stopListeningOnly() as Void {
        if (Sensor has :unregisterSensorDataListener) {
            try {
                Sensor.unregisterSensorDataListener();
            } catch (ex) {
            }
        }
    }

    public function onSensorData(sensorData as Sensor.SensorData) as Void {
        if (!_active && !_watchingMotion) {
            return;
        }
        var accel = sensorData.accelerometerData;
        if (accel == null) {
            return;
        }
        var xs = accel.x;
        var ys = accel.y;
        var zs = accel.z;
        if (xs == null || ys == null || zs == null) {
            return;
        }

        var nowMs = System.getTimer();
        if (_active && _enabled) {
            if (processAccelBatch(xs, ys, zs, nowMs) && _onRepCallback != null) {
                _onRepCallback.invoke();
            }
        } else if (_watchingMotion) {
            if (processMotionBatch(xs, ys, zs, nowMs)) {
                _watchingMotion = false;
                _motionStreakBatches = 0;
                stopListeningOnly();
                if (_onMotionStartCallback != null) {
                    _onMotionStartCallback.invoke(MOTION_CONSECUTIVE_BATCHES);
                }
            }
        }
    }

    // Returns true when sustained gym exercise motion is confirmed across consecutive batches
    public function processMotionBatch(
        xs as Array<Number>,
        ys as Array<Number>,
        zs as Array<Number>,
        nowMs as Number
    ) as Boolean {
        if (!_watchingMotion) {
            return false;
        }

        var count = xs.size();
        if (ys.size() < count) { count = ys.size(); }
        if (zs.size() < count) { count = zs.size(); }
        if (count == 0) {
            return false;
        }

        var activeSamples = 0;
        for (var i = 0; i < count; i++) {
            var fx = xs[i].toFloat();
            var fy = ys[i].toFloat();
            var fz = zs[i].toFloat();
            var mag = Math.sqrt((fx * fx) + (fy * fy) + (fz * fz)).toFloat();

            if (!_initialized) {
                _filteredMag = mag;
                _baselineMag = mag;
                _initialized = true;
                continue;
            }

            _filteredMag = (LPF_ALPHA * mag) + ((1.0f - LPF_ALPHA) * _filteredMag);
            _baselineMag = (BASELINE_ALPHA * _filteredMag) + ((1.0f - BASELINE_ALPHA) * _baselineMag);

            var delta = _filteredMag - _baselineMag;
            if (delta < 0.0f) {
                delta = -delta;
            }
            if (delta >= MOTION_START_THRESHOLD_MG) {
                activeSamples += 1;
            }
        }

        // Keep priming baseline during initial grace period so button-press drop doesn't trigger
        if ((nowMs - _motionWatchStartMs) < MOTION_GRACE_MS) {
            _motionStreakBatches = 0;
            return false;
        }

        if (activeSamples >= MOTION_ACTIVE_SAMPLES_MIN) {
            _motionStreakBatches += 1;
            if (_motionStreakBatches >= MOTION_CONSECUTIVE_BATCHES) {
                return true;
            }
        } else {
            _motionStreakBatches = 0;
        }
        return false;
    }

    public function processAccelBatch(
        xs as Array<Number>,
        ys as Array<Number>,
        zs as Array<Number>,
        nowMs as Number
    ) as Boolean {
        if (!_active || !_enabled) {
            return false;
        }

        var count = xs.size();
        if (ys.size() < count) {
            count = ys.size();
        }
        if (zs.size() < count) {
            count = zs.size();
        }
        if (count == 0) {
            return false;
        }

        var stepMs = (1000 / _sampleRate);
        var batchStartMs = nowMs - (count * stepMs);
        var repAdded = false;

        for (var i = 0; i < count; i++) {
            var fx = xs[i].toFloat();
            var fy = ys[i].toFloat();
            var fz = zs[i].toFloat();
            var mag = Math.sqrt((fx * fx) + (fy * fy) + (fz * fz)).toFloat();

            if (!_initialized) {
                _filteredMag = mag;
                _baselineMag = mag;
                _initialized = true;
                continue;
            }

            // Exponential low-pass filter to remove high-frequency tremor
            _filteredMag = (LPF_ALPHA * mag) + ((1.0f - LPF_ALPHA) * _filteredMag);
            // Slow-tracking gravity baseline
            _baselineMag = (BASELINE_ALPHA * _filteredMag) + ((1.0f - BASELINE_ALPHA) * _baselineMag);

            var delta = _filteredMag - _baselineMag;
            if (delta < 0.0f) {
                delta = -delta;
            }

            if (!_inPeak) {
                if (delta >= PEAK_HIGH_MG) {
                    _inPeak = true;
                }
            } else {
                if (delta <= PEAK_LOW_MG) {
                    var sampleTimeMs = batchStartMs + (i * stepMs);
                    if ((sampleTimeMs - _lastRepTimeMs) >= COOLDOWN_MS) {
                        _repCount += 1;
                        _autoCounted += 1;
                        _lastRepTimeMs = sampleTimeMs;
                        repAdded = true;
                    }
                    _inPeak = false;
                }
            }
        }

        return repAdded;
    }
}
