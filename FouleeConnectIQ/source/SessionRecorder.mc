import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Sensor;
import Toybox.Time;
import Toybox.WatchUi;

//! The session's recording, and nothing else: the watch's own FIT recorder
//! does the measuring (ADR 0009, D2). Duration, distance and heart rate are
//! read back from `Activity.getActivityInfo()`, never recomputed here.
//!
//! The activity lands in Garmin Connect like any other, and Garmin Connect
//! writes it to Santé: Foulée on the watch keeps no outing of its own.
//! The FIT developer field naming Foulée's sport (#748): a trail, a treadmill
//! or a yoga session reads back as Foulée recorded it, whatever Garmin Connect
//! makes of the sport and sub-sport. Its id and name never change: Garmin
//! Connect keys the field by them.
const SPORT_FIELD_ID = 0;
const SPORT_FIELD_NAME = "foulee_sport";
//! The longest `SportCatalog.IDS` entry, « indoorRunning », and its end.
const SPORT_FIELD_LENGTH = 16;

(:typecheck([disableBackgroundCheck, disableGlanceCheck]))
class SessionRecorder {

    private var _session as ActivityRecording.Session?;
    private var _sport as Number;
    private var _poolMeters as Float?;
    private var _startSteps as Number = 0;
    private var _startedAt as Number = 0;
    private var _route as Array<Number> = [] as Array<Number>;

    //! `sport` is a `SportCatalog` index; `poolMeters` the pool of a swim
    //! (#846), null for any other sport.
    function initialize(sport as Number, poolMeters as Float?) {
        _sport = sport;
        _poolMeters = poolMeters;
    }

    function sport() as Number {
        return _sport;
    }

    //! The lengths swum over `meters`, null out of the pool.
    function lengths(meters as Number) as Number? {
        var pool = _poolMeters;
        return pool != null ? SessionMath.lengths(meters, pool) : null;
    }

    //! Recording, as opposed to paused or finished.
    function isRecording() as Boolean {
        var session = _session;
        return session != null && session.isRecording();
    }

    //! The GPS only outdoors: indoors it has nothing to record, and costs the
    //! battery.
    function start() as Void {
        if (SportCatalog.isOutdoor(_sport)) {
            Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
        }
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE]);
        var options = {
            :name => WatchUi.loadResource(SportCatalog.name(_sport)) as String,
            :sport => SportCatalog.activitySport(_sport),
            :subSport => SportCatalog.activitySubSport(_sport)
        } as {:name as String, :sport as Activity.Sport, :subSport as Activity.SubSport, :poolLength as Float};
        // Lap swimming needs the pool, or the watch counts nothing.
        var pool = _poolMeters;
        if (pool != null) {
            options[:poolLength] = pool;
        }
        var session = ActivityRecording.createSession(options);
        var field = session.createField(SPORT_FIELD_NAME, SPORT_FIELD_ID, FitContributor.DATA_TYPE_STRING, {
            :mesgType => FitContributor.MESG_TYPE_SESSION,
            :count => SPORT_FIELD_LENGTH
        });
        field.setData(SportCatalog.IDS[_sport]);
        session.start();
        _session = session;
        _startSteps = todaySteps();
        _startedAt = Time.now().value();
    }

    //! Duration (s), distance (m), climb (m, #536), descent (m, #566), steps,
    //! heart rate (bpm, 0 when none), start and end (epoch s) of the session
    //! so far, and its `SportCatalog` sport (#748), for the summary and the
    //! mirror. Read before `save`, while the recorder still
    //! holds them.
    function summary() as Dictionary<Symbol, Number> {
        var seconds = 0;
        var meters = 0;
        var ascent = 0;
        var descent = 0;
        var heartRate = 0;
        var info = Activity.getActivityInfo();
        if (info != null) {
            var currentHeartRate = info.currentHeartRate;
            if (currentHeartRate != null) {
                heartRate = currentHeartRate;
            }
            var timerTime = info.timerTime;
            if (timerTime != null) {
                seconds = timerTime / 1000;
            }
            var distance = info.elapsedDistance;
            if (distance != null) {
                meters = distance.toNumber();
            }
            var totalAscent = info.totalAscent;
            if (totalAscent != null) {
                ascent = totalAscent.toNumber();
            }
            var totalDescent = info.totalDescent;
            if (totalDescent != null) {
                descent = totalDescent.toNumber();
            }
        }
        return {
            :seconds => seconds,
            :meters => meters,
            :ascent => ascent,
            :descent => descent,
            :steps => SessionMath.stepsBetween(_startSteps, todaySteps()),
            :heartRate => heartRate,
            :startedAt => _startedAt,
            :endedAt => Time.now().value(),
            :sport => _sport
        };
    }

    private function todaySteps() as Number {
        return DailySnapshot.readMetrics($.readActivityInfo())[DailySnapshot.METRIC_STEPS];
    }

    function pause() as Void {
        var session = _session;
        if (session != null && session.isRecording()) {
            session.stop();
        }
    }

    function resume() as Void {
        var session = _session;
        if (session != null && !session.isRecording()) {
            session.start();
        }
    }

    //! Ends the session into Garmin Connect.
    function save() as Void {
        var session = _session;
        if (session != null) {
            pause();
            session.save();
        }
        release();
    }

    //! Ends the session without leaving a trace.
    function discard() as Void {
        var session = _session;
        if (session != null) {
            pause();
            session.discard();
        }
        release();
    }

    //! The recorder uses every fix; the route the phone gets keeps the
    //! usable ones, a step apart, while the session records (ADR 0009, D7).
    function onPosition(info as Position.Info) as Void {
        var location = info.position;
        var accuracy = info.accuracy;
        var usable = accuracy == Position.QUALITY_USABLE || accuracy == Position.QUALITY_GOOD;
        if (location == null || !usable || !isRecording()) {
            return;
        }
        var degrees = location.toDegrees();
        _route = RouteMath.extend(_route, RouteMath.toFixed(degrees[0]), RouteMath.toFixed(degrees[1]));
    }

    //! The route recorded so far, for the Plan page.
    function routeSoFar() as Array<Number> {
        return _route;
    }

    //! The route for the summary, cut down to what the outbox carries.
    function route() as Array<Number> {
        return RouteMath.thin(_route, RouteMath.MAX_POINTS);
    }

    private function release() as Void {
        _session = null;
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
        Sensor.setEnabledSensors([]);
    }
}
