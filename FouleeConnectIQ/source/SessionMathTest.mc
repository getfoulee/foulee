import Toybox.Lang;
import Toybox.Test;

(:test)
function sessionClockPromotesPastTheHour(logger as Logger) as Boolean {
    Test.assertEqual(SessionMath.clock(0), "00:00");
    Test.assertEqual(SessionMath.clock(462), "07:42");
    Test.assertEqual(SessionMath.clock(3725), "1:02:05");
    return true;
}

(:test)
function sessionPaceDividesTheStretch(logger as Logger) as Boolean {
    Test.assert("6'10\"/km".equals(SessionMath.pace(370, 1000, false)));
    Test.assert("6'10\"/km".equals(SessionMath.pace(925, 2500, false)));
    return true;
}

(:test)
function sessionPaceReadsPerMile(logger as Logger) as Boolean {
    // 370 s/km is 595.5 s/mi.
    Test.assert("9'55\"/mi".equals(SessionMath.pace(370, 1000, true)));
    // 2.75 m/s is 585.2 s/mi: 585 running (step 5), 590 walking (step 10).
    Test.assert("9'45\"/mi".equals(SessionMath.livePace(2.75f, true, true)));
    Test.assert("9'50\"/mi".equals(SessionMath.livePace(2.75f, false, true)));
    // The silence is a speed's: the same stretch says nothing in either unit.
    Test.assert(SessionMath.pace(99 * 60, 1000, true) == null);
    Test.assert(SessionMath.livePace(0.1f, false, true) == null);
    return true;
}

(:test)
function sessionPaceIsSilentWhenItWouldLie(logger as Logger) as Boolean {
    Test.assert(SessionMath.pace(30, 49, false) == null);
    Test.assert(SessionMath.pace(0, 1000, false) == null);
    Test.assert(SessionMath.pace(99 * 60, 1000, false) == null);
    return true;
}

(:test)
function sessionLivePaceRoundsToTheSport(logger as Logger) as Boolean {
    // 2.75 m/s is 363.6 s/km: 365 running (step 5), 360 walking (step 10).
    Test.assert("6'05\"/km".equals(SessionMath.livePace(2.75f, true, false)));
    Test.assert("6'00\"/km".equals(SessionMath.livePace(2.75f, false, false)));
    Test.assert(SessionMath.livePace(null, true, false) == null);
    Test.assert(SessionMath.livePace(0.0f, false, false) == null);
    Test.assert(SessionMath.livePace(0.1f, false, false) == null);
    return true;
}

(:test)
function sessionStepsSurviveMidnight(logger as Logger) as Boolean {
    Test.assertEqual(SessionMath.stepsBetween(8000, 9200), 1200);
    Test.assertEqual(SessionMath.stepsBetween(9800, 300), 300);
    return true;
}

(:test)
function sessionKilometerAlertFiresOnceAtTheBoundary(logger as Logger) as Boolean {
    var kilometer = DisplayUnits.splitMeters(false);
    Test.assertEqual(SessionMath.splitCrossed(990, 999, kilometer), 0);
    Test.assertEqual(SessionMath.splitCrossed(999, 1000, kilometer), 1);
    Test.assertEqual(SessionMath.splitCrossed(999, 1003, kilometer), 1);
    Test.assertEqual(SessionMath.splitCrossed(1003, 1010, kilometer), 0);
    Test.assertEqual(SessionMath.splitCrossed(1950, 3020, kilometer), 3);
    return true;
}

(:test)
function sessionMileAlertFiresOnceAtTheBoundary(logger as Logger) as Boolean {
    var mile = DisplayUnits.splitMeters(true);
    Test.assertEqual(SessionMath.splitCrossed(999, 1003, mile), 0);
    Test.assertEqual(SessionMath.splitCrossed(1605, 1609, mile), 0);
    Test.assertEqual(SessionMath.splitCrossed(1609, 1610, mile), 1);
    Test.assertEqual(SessionMath.splitCrossed(1610, 1700, mile), 0);
    Test.assertEqual(SessionMath.splitCrossed(1700, 5000, mile), 3);
    return true;
}

(:test)
function sessionElevationShowsWhatWasMeasured(logger as Logger) as Boolean {
    Test.assert("D+ 120 m · D- 115 m".equals(SessionMath.elevation(120, 115, false)));
    Test.assert("D+ 120 m".equals(SessionMath.elevation(120, 0, false)));
    Test.assert("D- 40 m".equals(SessionMath.elevation(0, 40, false)));
    Test.assert(SessionMath.elevation(0, 0, false) == null);
    return true;
}

(:test)
function sessionElevationReadsInFeet(logger as Logger) as Boolean {
    Test.assert("D+ 394 ft · D- 377 ft".equals(SessionMath.elevation(120, 115, true)));
    Test.assert("D- 3 ft".equals(SessionMath.elevation(0, 1, true)));
    Test.assert(SessionMath.elevation(0, 0, true) == null);
    return true;
}

(:test)
function displayMilesTruncateToOneDecimal(logger as Logger) as Boolean {
    Test.assertEqual(DisplayUnits.miles(0, "."), "0.0");
    Test.assertEqual(DisplayUnits.miles(160900, "."), "0.9");
    Test.assertEqual(DisplayUnits.miles(161000, "."), "1.0");
    Test.assertEqual(DisplayUnits.miles(634000, "."), "3.9");
    Test.assertEqual(DisplayUnits.miles(4219500, ","), "26,2");
    return true;
}

(:test)
function displayYardsAndMetresRoundTrip(logger as Logger) as Boolean {
    Test.assertEqual(DisplayUnits.yards(22.86), 25);
    Test.assertEqual(DisplayUnits.yards(DisplayUnits.metersFromYards(20)), 20);
    Test.assertEqual(DisplayUnits.yards(DisplayUnits.metersFromYards(109)), 109);
    Test.assertEqual(DisplayUnits.feet(1000), 3281);
    return true;
}

(:test)
function lengthsCountWholeLengthsOfThePool(logger as Logger) as Boolean {
    Test.assertEqual(SessionMath.lengths(0, 25.0), 0);
    Test.assertEqual(SessionMath.lengths(500, 25.0), 20);
    Test.assertEqual(SessionMath.lengths(1000, 100.0 / 3), 30);
    Test.assertEqual(SessionMath.lengths(457, 22.86), 20);
    return true;
}
