import Toybox.Lang;
import Toybox.Test;

(:test)
function sportMenuPutsTheLastSportFirst(logger as Logger) as Boolean {
    var all = [true, true, true, true, true, true, true, true, true, true, true] as Array<Boolean>;
    var menu = SportCatalog.menu(SportCatalog.YOGA, all);
    Test.assertEqual(menu.size(), SportCatalog.COUNT);
    Test.assertEqual(menu[0], SportCatalog.YOGA);
    Test.assertEqual(menu[1], SportCatalog.WALKING);
    Test.assertEqual(menu[SportCatalog.COUNT - 1], SportCatalog.POOL_SWIMMING);
    return true;
}

(:test)
function sportMenuStartsWithWalkingBeforeTheFirstSession(logger as Logger) as Boolean {
    var all = [true, true, true, true, true, true, true, true, true, true, true] as Array<Boolean>;
    var menu = SportCatalog.menu(null, all);
    Test.assertEqual(menu.size(), SportCatalog.COUNT);
    Test.assertEqual(menu[0], SportCatalog.WALKING);
    // A stored sport this build does not know is ignored.
    Test.assertEqual(SportCatalog.menu(42, all)[0], SportCatalog.WALKING);
    return true;
}

(:test)
function sportMenuLeavesOutWhatTheWatchCannotRecord(logger as Logger) as Boolean {
    var noHiit = [true, true, true, true, true, false, true, true, true, true, true] as Array<Boolean>;
    var menu = SportCatalog.menu(SportCatalog.HIIT, noHiit);
    Test.assertEqual(menu.size(), SportCatalog.COUNT - 1);
    Test.assertEqual(menu[0], SportCatalog.WALKING);
    Test.assert(menu.indexOf(SportCatalog.HIIT) == -1);
    return true;
}

(:test)
function sportsShowWhatTheyMeasure(logger as Logger) as Boolean {
    Test.assert(SportCatalog.isOutdoor(SportCatalog.HIKING) && SportCatalog.hasDistance(SportCatalog.HIKING));
    Test.assert(!SportCatalog.isOutdoor(SportCatalog.TREADMILL) && SportCatalog.hasDistance(SportCatalog.TREADMILL));
    Test.assert(!SportCatalog.hasDistance(SportCatalog.STRENGTH) && !SportCatalog.hasDistance(SportCatalog.ELLIPTICAL));
    Test.assert(SportCatalog.isRunning(SportCatalog.TRAIL) && !SportCatalog.isRunning(SportCatalog.HIKING));
    // A swim has a distance, but neither a pace per kilometre nor steps.
    Test.assert(SportCatalog.hasDistance(SportCatalog.POOL_SWIMMING) && !SportCatalog.isOnFoot(SportCatalog.POOL_SWIMMING));
    Test.assert(!SportCatalog.isOutdoor(SportCatalog.POOL_SWIMMING));
    Test.assertEqual(SportCatalog.IDS.size(), SportCatalog.COUNT);
    return true;
}
