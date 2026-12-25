import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

//! The units the app shows, which are the watch's own (#1674): miles, feet
//! and yards on a watch set to statute units, each figure following its own
//! setting. Only what is drawn changes: what is stored, recorded or sent to
//! the iPhone stays metric (`docs/garmin-messages.md`). Connect IQ has no
//! setting for a volume, so the water stays in millilitres.
(:typecheck([disableBackgroundCheck, disableGlanceCheck]))
module DisplayUnits {

    const METERS_PER_MILE = 1609.344;
    const METERS_PER_YARD = 0.9144;
    const FEET_PER_METER = 3.28084;

    function milesForDistance() as Boolean {
        return System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE;
    }

    function milesForPace() as Boolean {
        return System.getDeviceSettings().paceUnits == System.UNIT_STATUTE;
    }

    function feetForElevation() as Boolean {
        return System.getDeviceSettings().elevationUnits == System.UNIT_STATUTE;
    }

    //! "3,4 km", "3.4 km", or "2.1 mi" on a watch that counts in miles.
    function distance(centimeters as Number) as String {
        if (milesForDistance()) {
            return miles(centimeters, SnapshotFormat.decimalSeparator()) + " "
                + WatchUi.loadResource($.Rez.Strings.UnitMiles);
        }
        return SnapshotFormat.kilometers(centimeters, SnapshotFormat.decimalSeparator()) + " "
            + WatchUi.loadResource($.Rez.Strings.UnitKilometers);
    }

    //! "2.1" with ".", "2,1" with ",": miles to one decimal, truncated like
    //! `SnapshotFormat.kilometers`.
    function miles(centimeters as Number, separator as String) as String {
        var tenths = (centimeters / (METERS_PER_MILE * 10)).toNumber();
        return (tenths / 10).format("%d") + separator + (tenths % 10).format("%d");
    }

    //! The stretch the session alerts at: a mile, or a kilometre.
    function splitMeters(miles as Boolean) as Float {
        return miles ? METERS_PER_MILE : 1000.0;
    }

    //! A pace per kilometre as a pace per mile, to the second.
    function secondsPerMile(secondsPerKm as Float) as Float {
        return secondsPerKm * METERS_PER_MILE / 1000;
    }

    function feet(meters as Number) as Number {
        return Math.round(meters * FEET_PER_METER).toNumber();
    }

    function yards(meters as Float) as Number {
        return Math.round(meters / METERS_PER_YARD).toNumber();
    }

    function metersFromYards(yards as Number) as Float {
        return yards * METERS_PER_YARD;
    }
}
