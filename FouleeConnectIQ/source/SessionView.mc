import Toybox.Activity;
import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

//! How long the kilometre or mile just completed stays over the figures.
const SPLIT_ALERT_MS = 4000;

//! The Séance page: clock, distance, pace of the moment, heart rate, like the
//! Apple Watch's session (ADR 0009, D4). A sport that goes nowhere shows its
//! clock and heart rate alone, never « 0,00 km » (#748). START pauses.
(:typecheck([disableBackgroundCheck, disableGlanceCheck]))
class SessionView extends WatchUi.View {

    private var _recorder as SessionRecorder;
    private var _refresh as Timer.Timer?;
    private var _lastMeters as Number = 0;
    private var _alertSplit as Number = 0;
    private var _alertUntil as Number = 0;

    function initialize(recorder as SessionRecorder) {
        View.initialize();
        _recorder = recorder;
    }

    function onShow() as Void {
        var refresh = new Timer.Timer();
        refresh.start(method(:requestRefresh), 1000, true);
        _refresh = refresh;
    }

    function onHide() as Void {
        var refresh = _refresh;
        if (refresh != null) {
            refresh.stop();
        }
        _refresh = null;
    }

    function requestRefresh() as Void {
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var info = Activity.getActivityInfo();
        var seconds = 0;
        var meters = 0;
        var speed = info != null ? info.currentSpeed : null;
        var heartRate = info != null ? info.currentHeartRate : null;
        if (info != null) {
            var timerTime = info.timerTime;
            if (timerTime != null) {
                seconds = timerTime / 1000;
            }
            var distance = info.elapsedDistance;
            if (distance != null) {
                meters = distance.toNumber();
            }
        }
        var sport = _recorder.sport();
        if (SportCatalog.hasDistance(sport)) {
            noteSplit(meters);
        }

        var width = dc.getWidth();
        var height = dc.getHeight();
        var centered = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var heartRateText = heartRate != null ? heartRate.format("%d") + " bpm" : "-- bpm";

        if (!SportCatalog.hasDistance(sport)) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, height * 40 / 100, Graphics.FONT_NUMBER_MEDIUM, SessionMath.clock(seconds), centered);
            dc.setColor(MetricPalette.HEART_RATE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, height * 65 / 100, Graphics.FONT_SMALL, heartRateText, centered);
            return;
        }

        if (System.getTimer() < _alertUntil) {
            dc.setColor(MetricPalette.DISTANCE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, height / 2, Graphics.FONT_LARGE,
                Lang.format(WatchUi.loadResource(
                    DisplayUnits.milesForDistance() ? $.Rez.Strings.MileDone : $.Rez.Strings.KilometerDone
                ) as String, [_alertSplit]),
                centered);
            return;
        }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, height * 30 / 100, Graphics.FONT_NUMBER_MEDIUM, SessionMath.clock(seconds), centered);
        dc.setColor(MetricPalette.DISTANCE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, height * 52 / 100, Graphics.FONT_SMALL, DisplayUnits.distance(meters * 100), centered);

        // On foot the pace, in a pool the lengths (#846).
        var lengths = _recorder.lengths(meters);
        var third = lengths != null
            ? Lang.format(WatchUi.loadResource($.Rez.Strings.PoolLengths) as String, [lengths])
            : SessionMath.livePace(speed, SportCatalog.isRunning(sport), DisplayUnits.milesForPace());
        dc.setColor(MetricPalette.STEPS, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, height * 67 / 100, Graphics.FONT_SMALL, third != null ? third : "--", centered);

        dc.setColor(MetricPalette.HEART_RATE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, height * 82 / 100, Graphics.FONT_SMALL, heartRateText, centered);
    }

    //! Vibrates and shows the kilometre for a few seconds when one is
    //! completed (the Apple Watch's alert, #382): the mile on a watch that
    //! counts the distance in miles.
    private function noteSplit(meters as Number) as Void {
        var split = SessionMath.splitCrossed(
            _lastMeters, meters, DisplayUnits.splitMeters(DisplayUnits.milesForDistance())
        );
        _lastMeters = meters;
        if (split == 0) {
            return;
        }
        _alertSplit = split;
        _alertUntil = System.getTimer() + $.SPLIT_ALERT_MS;
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(100, 400)]);
        }
    }
}
