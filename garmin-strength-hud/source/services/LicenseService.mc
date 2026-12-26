import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

/**
 * Hardware-bound watch licensing & trial state.
 * - Built-in 4 plans + Free Gym + full HUD/timers/FIT are FREE forever.
 * - Custom synced workouts include FREE_TRIAL_CUSTOM_RUNS trial sessions,
 *   then unlock permanently via Lifetime Pro bound to hardware `watchId`.
 * - Set PAID_STORE_BUILD = true when exporting a paid Garmin Connect IQ Store listing.
 */
module LicenseService {

    public const PAID_STORE_BUILD = false;
    public const ENFORCE_TRIAL_GATE = false;
    public const FREE_TRIAL_CUSTOM_RUNS = 3;

    const KEY_WATCH_ID_FALLBACK = "lic_watch_id_fb";
    const KEY_PRO_ACTIVE = "lic_pro_active";
    const KEY_PRO_PLAN = "lic_pro_plan";
    const KEY_PRO_UPDATED = "lic_pro_ts";
    const KEY_TRIAL_USED = "lic_trial_used";

    // Built-in plan IDs from DefaultSchedule.mc (always free)
    public function isBuiltInPlanId(planId as String) as Boolean {
        return planId.equals("free")
            || planId.equals("full_body")
            || planId.equals("push")
            || planId.equals("pull")
            || planId.equals("legs");
    }

    /**
     * Permanent hardware identifier for this watch + Strength HUD app.
     * Uses Garmin's uniqueIdentifier (deterministic SHA-1), with a safe persisted
     * fallback when running in environments that omit uniqueIdentifier.
     */
    public function getWatchId() as String {
        var settings = System.getDeviceSettings();
        if (settings has :uniqueIdentifier) {
            var uid = settings.uniqueIdentifier;
            if (uid instanceof String && (uid as String).length() >= 8) {
                return uid as String;
            }
        }
        var cached = Application.Storage.getValue(KEY_WATCH_ID_FALLBACK);
        if (cached instanceof String && (cached as String).length() >= 8) {
            return cached as String;
        }
        var fallback = "sim_" + Time.now().value().format("%d");
        try {
            Application.Storage.setValue(KEY_WATCH_ID_FALLBACK, fallback);
        } catch (ex) {
        }
        return fallback;
    }

    public function isPro() as Boolean {
        if (PAID_STORE_BUILD) {
            return true;
        }
        var raw = Application.Storage.getValue(KEY_PRO_ACTIVE);
        return (raw instanceof Boolean) ? (raw as Boolean) : false;
    }

    public function getTrialUsed() as Number {
        var raw = Application.Storage.getValue(KEY_TRIAL_USED);
        return (raw instanceof Number) ? (raw as Number) : 0;
    }

    public function getTrialRemaining() as Number {
        if (isPro()) {
            return 999;
        }
        var rem = FREE_TRIAL_CUSTOM_RUNS - getTrialUsed();
        return (rem > 0) ? rem : 0;
    }

    public function canStartPlan(planId as String) as Boolean {
        if (!ENFORCE_TRIAL_GATE || isPro() || isBuiltInPlanId(planId)) {
            return true;
        }
        return getTrialRemaining() > 0;
    }

    public function recordPlanStarted(planId as String) as Void {
        if (isPro() || isBuiltInPlanId(planId)) {
            return;
        }
        var used = getTrialUsed() + 1;
        try {
            Application.Storage.setValue(KEY_TRIAL_USED, used);
        } catch (ex) {
        }
    }

    public function applyServerLicense(licDict as Dictionary) as Void {
        var pro = WorkoutModels.parseBool(licDict, "pro", false);
        var plan = WorkoutModels.parseStr(licDict, "plan", pro ? "lifetime" : "free");
        setProStatus(pro, plan);
    }

    public function setProStatus(active as Boolean, plan as String) as Void {
        try {
            Application.Storage.setValue(KEY_PRO_ACTIVE, active);
            Application.Storage.setValue(KEY_PRO_PLAN, plan);
            Application.Storage.setValue(KEY_PRO_UPDATED, Time.now().value());
        } catch (ex) {
        }
    }

    public function resetForTest() as Void {
        try {
            Application.Storage.deleteValue(KEY_PRO_ACTIVE);
            Application.Storage.deleteValue(KEY_PRO_PLAN);
            Application.Storage.deleteValue(KEY_PRO_UPDATED);
            Application.Storage.deleteValue(KEY_TRIAL_USED);
        } catch (ex) {
        }
    }

    public function getStatusSummary() as String {
        if (isPro()) {
            return I18n.str(Rez.Strings.LicenseProActive);
        }
        return I18n.str(Rez.Strings.LicenseTrialPrefix)
            + getTrialRemaining().format("%d")
            + "/"
            + FREE_TRIAL_CUSTOM_RUNS.format("%d");
    }
}
