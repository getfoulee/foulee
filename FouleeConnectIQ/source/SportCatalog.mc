import Toybox.Activity;
import Toybox.Application.Storage;
import Toybox.Lang;

//! The sports the Garmin app records (#748), each a configuration rather than
//! a branch, like `SportDescriptor` on the phone (ADR 0018).
//!
//! A sport is its index in the tables below. The index is stored (the last
//! sport) and never renumbered: a new sport goes at the end. The `Activity`
//! pairs are the phone's `SportDescriptor.garmin`, pinned by tests on both
//! sides; the names are `SportID`'s raw values.
(:typecheck([disableBackgroundCheck, disableGlanceCheck]))
module SportCatalog {

    const WALKING = 0;
    const RUNNING = 1;
    const HIKING = 2;
    const TRAIL = 3;
    const STRENGTH = 4;
    const HIIT = 5;
    const YOGA = 6;
    const ROWING = 7;
    const ELLIPTICAL = 8;
    const TREADMILL = 9;
    //! Lengths in a pool (#846), counted by the watch against the pool
    //! length asked before it starts (`PoolLength`).
    const POOL_SWIMMING = 10;
    const COUNT = 11;

    const KEY_LAST = "lastSport";

    //! `SportID` raw values, for the FIT file's own field.
    const IDS = [
        "walking", "running", "hiking", "trailRunning", "strength",
        "hiit", "yoga", "rowing", "elliptical", "indoorRunning", "poolSwimming"
    ] as Array<String>;

    //! Ran, as opposed to walked: the live pace rounds by 5 s/km, not 10.
    function isRunning(sport as Number) as Boolean {
        return sport == RUNNING || sport == TRAIL || sport == TREADMILL;
    }

    //! Outdoors: the GPS records a route, and the Plan page draws it.
    function isOutdoor(sport as Number) as Boolean {
        return sport <= TRAIL;
    }

    //! A distance: on foot, outdoors or on a treadmill, and lengths in a
    //! pool. The other sports go nowhere, and show their duration and heart
    //! rate alone.
    function hasDistance(sport as Number) as Boolean {
        return isOnFoot(sport) || sport == POOL_SWIMMING;
    }

    //! A pace per kilometre and steps: a distance covered on foot. A swim
    //! counts lengths instead.
    function isOnFoot(sport as Number) as Boolean {
        return isOutdoor(sport) || sport == TREADMILL;
    }

    function activitySport(sport as Number) as Activity.Sport {
        var sports = [
            Activity.SPORT_WALKING, Activity.SPORT_RUNNING, Activity.SPORT_HIKING, Activity.SPORT_RUNNING,
            Activity.SPORT_TRAINING, Activity.SPORT_HIIT, Activity.SPORT_TRAINING, Activity.SPORT_ROWING,
            Activity.SPORT_FITNESS_EQUIPMENT, Activity.SPORT_RUNNING, Activity.SPORT_SWIMMING
        ] as Array<Activity.Sport>;
        return sports[sport];
    }

    function activitySubSport(sport as Number) as Activity.SubSport {
        var subSports = [
            Activity.SUB_SPORT_GENERIC, Activity.SUB_SPORT_GENERIC, Activity.SUB_SPORT_GENERIC, Activity.SUB_SPORT_TRAIL,
            Activity.SUB_SPORT_STRENGTH_TRAINING, Activity.SUB_SPORT_GENERIC, Activity.SUB_SPORT_YOGA,
            Activity.SUB_SPORT_INDOOR_ROWING, Activity.SUB_SPORT_ELLIPTICAL, Activity.SUB_SPORT_TREADMILL,
            Activity.SUB_SPORT_LAP_SWIMMING
        ] as Array<Activity.SubSport>;
        return subSports[sport];
    }

    function name(sport as Number) as ResourceId {
        var names = [
            $.Rez.Strings.SportWalk, $.Rez.Strings.SportRun, $.Rez.Strings.SportHike, $.Rez.Strings.SportTrail,
            $.Rez.Strings.SportStrength, $.Rez.Strings.SportHiit, $.Rez.Strings.SportYoga, $.Rez.Strings.SportRowing,
            $.Rez.Strings.SportElliptical, $.Rez.Strings.SportTreadmill, $.Rez.Strings.SportPool
        ] as Array<ResourceId>;
        return names[sport];
    }

    //! What this watch can record: a sport needs its `Activity` values in the
    //! firmware, and an outdoor one needs the GPS.
    function isAvailable(sport as Number) as Boolean {
        if (isOutdoor(sport)) {
            return Toybox has :Position;
        }
        if (sport == HIIT) {
            return Activity has :SPORT_HIIT;
        }
        if (sport == YOGA) {
            return Activity has :SUB_SPORT_YOGA;
        }
        if (sport == POOL_SWIMMING) {
            return Activity has :SUB_SPORT_LAP_SWIMMING;
        }
        return true;
    }

    //! The menu START opens: `last` first, then the other sports in the
    //! catalogue's order, so a sport never moves between two visits. `last`
    //! is null before the first session, or when it is not `available`.
    function menu(last as Number?, available as Array<Boolean>) as Array<Number> {
        var sports = [] as Array<Number>;
        if (last != null && last >= 0 && last < COUNT && available[last]) {
            sports.add(last);
        }
        for (var sport = 0; sport < COUNT; sport += 1) {
            if (sport != last && available[sport]) {
                sports.add(sport);
            }
        }
        return sports;
    }

    //! The sports this watch records, in the menu's order.
    function menuOnThisWatch() as Array<Number> {
        var available = [] as Array<Boolean>;
        for (var sport = 0; sport < COUNT; sport += 1) {
            available.add(isAvailable(sport));
        }
        return menu(lastSport(), available);
    }

    //! The sport of the last session started on this watch, or null.
    function lastSport() as Number? {
        var stored = Storage.getValue(KEY_LAST);
        return stored instanceof Lang.Number ? stored : null;
    }

    function remember(sport as Number) as Void {
        Storage.setValue(KEY_LAST, sport);
    }
}
