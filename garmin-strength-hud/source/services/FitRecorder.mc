import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.FitContributor;
import Toybox.Lang;

class FitRecorder {

    // Field IDs matching resources/fit/fit_contributions.xml
    private const FIELD_EXERCISE_HASH = 0;
    private const FIELD_SET_NUM = 1;
    private const FIELD_REPS = 2;
    private const FIELD_WEIGHT_KG = 3;
    private const FIELD_SET_DUR_SEC = 4;
    private const FIELD_REST_DUR_SEC = 5;
    private const FIELD_TOTAL_VOLUME = 6;
    private const FIELD_TOTAL_SETS = 7;

    private var _session as ActivityRecording.Session?;
    private var _fieldExerciseHash as FitContributor.Field?;
    private var _fieldSetNum as FitContributor.Field?;
    private var _fieldReps as FitContributor.Field?;
    private var _fieldWeight as FitContributor.Field?;
    private var _fieldSetDur as FitContributor.Field?;
    private var _fieldRestDur as FitContributor.Field?;
    private var _fieldTotalVolume as FitContributor.Field?;
    private var _fieldTotalSets as FitContributor.Field?;

    public function initialize() {
    }

    public function startSession(sessionName as String) as Void {
        if (!(Toybox has :ActivityRecording)) {
            return;
        }
        if (_session != null) {
            return;
        }

        try {
            var sess = ActivityRecording.createSession({
                :name => sessionName,
                :sport => Activity.SPORT_TRAINING,
                :subSport => Activity.SUB_SPORT_STRENGTH_TRAINING
            });
            _session = sess;
            initFitFields(sess);
            sess.start();
        } catch (ex) {
            _session = null;
        }
    }

    private function initFitFields(sess as ActivityRecording.Session) as Void {
        if (!(Toybox has :FitContributor)) {
            return;
        }

        try {
            _fieldExerciseHash = sess.createField(
                "exercise_hash",
                FIELD_EXERCISE_HASH,
                FitContributor.DATA_TYPE_UINT32,
                { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "id" }
            );
            _fieldSetNum = sess.createField(
                "set_num",
                FIELD_SET_NUM,
                FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "set" }
            );
            _fieldReps = sess.createField(
                "reps",
                FIELD_REPS,
                FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "reps" }
            );
            _fieldWeight = sess.createField(
                "weight_kg",
                FIELD_WEIGHT_KG,
                FitContributor.DATA_TYPE_FLOAT,
                { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "kg" }
            );
            _fieldSetDur = sess.createField(
                "set_duration",
                FIELD_SET_DUR_SEC,
                FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "s" }
            );
            _fieldRestDur = sess.createField(
                "rest_duration",
                FIELD_REST_DUR_SEC,
                FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "s" }
            );
            _fieldTotalVolume = sess.createField(
                "total_volume",
                FIELD_TOTAL_VOLUME,
                FitContributor.DATA_TYPE_FLOAT,
                { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "kg" }
            );
            _fieldTotalSets = sess.createField(
                "total_sets",
                FIELD_TOTAL_SETS,
                FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "sets" }
            );
        } catch (ex) {
            // Continue recording standard FIT activity even if custom fields fail
        }
    }

    public function isRecording() as Boolean {
        var sess = _session;
        if (sess != null) {
            return sess.isRecording();
        }
        return false;
    }

    public function pauseSession() as Void {
        var sess = _session;
        if (sess != null && sess.isRecording()) {
            sess.stop();
        }
    }

    public function resumeSession() as Void {
        var sess = _session;
        if (sess != null && !sess.isRecording()) {
            sess.start();
        }
    }

    // Write all MESG_TYPE_LAP values BEFORE calling addLap() so they bind to this lap
    public function logSetLap(
        exerciseId as String,
        setNum as Number,
        reps as Number,
        weightKg as Float,
        setDurSec as Number,
        restDurSec as Number
    ) as Void {
        var sess = _session;
        if (sess == null || !sess.isRecording()) {
            return;
        }

        if (_fieldExerciseHash != null) {
            _fieldExerciseHash.setData(WorkoutModels.hashExerciseId(exerciseId));
        }
        if (_fieldSetNum != null) {
            _fieldSetNum.setData(setNum);
        }
        if (_fieldReps != null) {
            _fieldReps.setData(reps);
        }
        if (_fieldWeight != null) {
            _fieldWeight.setData(weightKg);
        }
        if (_fieldSetDur != null) {
            _fieldSetDur.setData(setDurSec);
        }
        if (_fieldRestDur != null) {
            _fieldRestDur.setData(restDurSec);
        }

        sess.addLap();
    }

    public function logCardioLap(phaseHash as Number, durationSec as Number) as Void {
        var sess = _session;
        if (sess == null || !sess.isRecording()) {
            return;
        }

        if (_fieldExerciseHash != null) {
            _fieldExerciseHash.setData(phaseHash);
        }
        if (_fieldSetNum != null) {
            _fieldSetNum.setData(0);
        }
        if (_fieldReps != null) {
            _fieldReps.setData(0);
        }
        if (_fieldWeight != null) {
            _fieldWeight.setData(0.0f);
        }
        if (_fieldSetDur != null) {
            _fieldSetDur.setData(durationSec);
        }
        if (_fieldRestDur != null) {
            _fieldRestDur.setData(0);
        }

        sess.addLap();
    }

    public function updateSessionSummary(totalVolumeKg as Float, totalSets as Number) as Void {
        if (_fieldTotalVolume != null) {
            _fieldTotalVolume.setData(totalVolumeKg);
        }
        if (_fieldTotalSets != null) {
            _fieldTotalSets.setData(totalSets);
        }
    }

    public function saveSession(totalVolumeKg as Float, totalSets as Number) as Void {
        var sess = _session;
        if (sess != null) {
            updateSessionSummary(totalVolumeKg, totalSets);
            if (sess.isRecording()) {
                sess.stop();
            }
            sess.save();
            _session = null;
        }
    }

    public function discardSession() as Void {
        var sess = _session;
        if (sess != null) {
            if (sess.isRecording()) {
                sess.stop();
            }
            sess.discard();
            _session = null;
        }
    }
}
