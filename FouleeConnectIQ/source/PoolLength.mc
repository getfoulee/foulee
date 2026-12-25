import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Math;

//! The length of the pool a swim is counted in (#846): the watch counts a
//! length at each turn and adds this distance for it. The same choice as on
//! the Apple Watch, `PoolLength` in FouleeDomain: four pools, or any other to
//! the metre.
(:typecheck([disableBackgroundCheck, disableGlanceCheck]))
module PoolLength {

    //! 25 m, 50 m, 33 m and 25 yards, in metres.
    const PRESETS = [25.0, 50.0, 100.0 / 3, 22.86] as Array<Float>;
    //! Any other pool, from the picker.
    const MIN_METERS = 10;
    const MAX_METERS = 100;
    //! The same range on a watch that counts in yards: 10.06 m to 99.67 m.
    const MIN_YARDS = 11;
    const MAX_YARDS = 109;
    //! 25 yards, the one pool not named in metres.
    const YARDS_25 = 22.86;

    const KEY_LAST = "poolLength";

    //! « 25 m », « 33 m », « 25 yd ». The four presets keep the name pools
    //! go by; any other reads in yards when `yards`, the watch's unit.
    function label(meters as Float, yards as Boolean) as String {
        if (same(meters, YARDS_25)) {
            return "25 yd";
        }
        if (yards && !isPreset(meters)) {
            return unitLabel(DisplayUnits.yards(meters), true);
        }
        return unitLabel(Math.round(meters).toNumber(), false);
    }

    //! « 17 m », « 19 yd ».
    function unitLabel(length as Number, yards as Boolean) as String {
        return length.format("%d") + (yards ? " yd" : " m");
    }

    function isPreset(meters as Float) as Boolean {
        for (var i = 0; i < PRESETS.size(); i += 1) {
            if (same(PRESETS[i], meters)) {
                return true;
            }
        }
        return false;
    }

    //! The pools the menu offers: `last` first, then the presets in their
    //! order, so a pool never moves between two swims. `last` is null before
    //! the first swim; a custom one heads the list too.
    function choices(last as Float?) as Array<Float> {
        var pools = [] as Array<Float>;
        if (last != null) {
            pools.add(last);
        }
        for (var i = 0; i < PRESETS.size(); i += 1) {
            if (last == null || !same(PRESETS[i], last)) {
                pools.add(PRESETS[i]);
            }
        }
        return pools;
    }

    //! The pool of the last swim on this watch, or null, or a stored value
    //! no picker could have given.
    function last() as Float? {
        return valid(Storage.getValue(KEY_LAST));
    }

    function remember(meters as Float) as Void {
        Storage.setValue(KEY_LAST, meters);
    }

    //! `value` as a pool length, null outside the picker's range.
    function valid(value as Object?) as Float? {
        if (!(value instanceof Lang.Float) || value < MIN_METERS || value > MAX_METERS) {
            return null;
        }
        return value;
    }

    function same(a as Float, b as Float) as Boolean {
        return (a - b).abs() < 0.01;
    }
}
