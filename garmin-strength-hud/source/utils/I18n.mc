import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Lightweight localization and unit preference helper (zero alloc inside hot draw loops
// when callers cache strings in initialize/onLayout).
module I18n {

    const KG_TO_LB = 2.20462f;

    function str(resId as Lang.ResourceId) as String {
        var val = WatchUi.loadResource(resId);
        if (val instanceof String) {
            return val;
        }
        return "";
    }

    // Weight unit preference: 0 = Auto (watch setting), 1 = kg, 2 = lb
    function getWeightUnitPref() as Number {
        try {
            var val = Application.Properties.getValue("weightUnits");
            if (val instanceof Number && (val == 1 || val == 2)) {
                return val;
            }
        } catch (ex) {
        }
        return 0;
    }

    function setWeightUnitPref(pref as Number) as Void {
        try {
            Application.Properties.setValue("weightUnits", pref);
        } catch (ex) {
        }
    }

    function isImperial() as Boolean {
        var pref = getWeightUnitPref();
        if (pref == 1) {
            return false;
        } else if (pref == 2) {
            return true;
        }
        var settings = System.getDeviceSettings();
        if (settings has :weightUnits && settings.weightUnits == System.UNIT_STATUTE) {
            return true;
        }
        return false;
    }

    function getUnitCode() as String {
        return isImperial() ? "lb" : "kg";
    }

    function getUnitLabel() as String {
        return isImperial() ? str(Rez.Strings.UnitLb) : str(Rez.Strings.UnitKg);
    }

    // Convert canonical kg to display value rounded cleanly to nearest 0.5 in lb (or 0.1 in kg)
    function kgToDisplay(weightKg as Float) as Float {
        if (weightKg <= 0.0f) {
            return 0.0f;
        }
        if (isImperial()) {
            var halfLbs = ((weightKg * KG_TO_LB * 2.0f) + 0.5f).toNumber();
            return halfLbs.toFloat() / 2.0f;
        }
        return weightKg;
    }

    // Convert a delta in display units (e.g. +5.0 lb or +2.5 kg) back to canonical kg
    function displayDeltaToKg(deltaDisplay as Float) as Float {
        if (isImperial()) {
            return deltaDisplay / KG_TO_LB;
        }
        return deltaDisplay;
    }

    // Snap a weight in kg after display-unit step adjustment so lb values stay exact (.0 or .5)
    function adjustWeightKgByDisplayDelta(weightKg as Float, deltaDisplay as Float) as Float {
        if (isImperial()) {
            var curLb = kgToDisplay(weightKg);
            var nextLb = curLb + deltaDisplay;
            if (nextLb < 0.0f) {
                nextLb = 0.0f;
            }
            var snappedHalf = ((nextLb * 2.0f) + 0.5f).toNumber();
            return (snappedHalf.toFloat() / 2.0f) / KG_TO_LB;
        }
        var nextKg = weightKg + deltaDisplay;
        if (nextKg < 0.0f) {
            nextKg = 0.0f;
        }
        var snappedTenth = ((nextKg * 10.0f) + 0.5f).toNumber();
        return snappedTenth.toFloat() / 10.0f;
    }

    function formatWeight(weightKg as Float, isBodyweight as Boolean) as String {
        if (isBodyweight) {
            return str(Rez.Strings.UnitBodyweight);
        }
        var unit = getUnitLabel();
        if (weightKg <= 0.0f) {
            return "-- " + unit;
        }
        var disp = kgToDisplay(weightKg);
        var tenths = ((disp * 10.0f) + 0.5f).toNumber();
        if ((tenths % 10) == 0) {
            return (tenths / 10).format("%d") + " " + unit;
        }
        return disp.format("%.1f") + " " + unit;
    }

    function formatVolume(totalVolumeKg as Float) as String {
        var unit = getUnitLabel();
        var disp = isImperial() ? (totalVolumeKg * KG_TO_LB) : totalVolumeKg;
        return disp.format("%.0f") + " " + unit;
    }
}