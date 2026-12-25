import Toybox.Lang;
import Toybox.Test;

(:test)
function poolLabelsNameMetresAndYards(logger as Logger) as Boolean {
    Test.assertEqual(PoolLength.label(25.0, false), "25 m");
    Test.assertEqual(PoolLength.label(100.0 / 3, false), "33 m");
    Test.assertEqual(PoolLength.label(22.86, false), "25 yd");
    Test.assertEqual(PoolLength.label(17.0, false), "17 m");
    return true;
}

(:test)
function poolLabelsReadInYardsOnAStatuteWatch(logger as Logger) as Boolean {
    // The presets keep their names; any other pool reads in yards.
    Test.assertEqual(PoolLength.label(25.0, true), "25 m");
    Test.assertEqual(PoolLength.label(50.0, true), "50 m");
    Test.assertEqual(PoolLength.label(100.0 / 3, true), "33 m");
    Test.assertEqual(PoolLength.label(22.86, true), "25 yd");
    Test.assertEqual(PoolLength.label(DisplayUnits.metersFromYards(20), true), "20 yd");
    Test.assertEqual(PoolLength.label(17.0, true), "19 yd");
    return true;
}

(:test)
function poolPickerInYardsStaysInTheValidRange(logger as Logger) as Boolean {
    Test.assert(PoolLength.valid(DisplayUnits.metersFromYards(PoolLength.MIN_YARDS)) != null);
    Test.assert(PoolLength.valid(DisplayUnits.metersFromYards(PoolLength.MAX_YARDS)) != null);
    Test.assert(PoolLength.valid(DisplayUnits.metersFromYards(PoolLength.MIN_YARDS - 1)) == null);
    Test.assert(PoolLength.valid(DisplayUnits.metersFromYards(PoolLength.MAX_YARDS + 1)) == null);
    return true;
}

(:test)
function poolChoicesPutTheLastPoolFirst(logger as Logger) as Boolean {
    var first = PoolLength.choices(null);
    Test.assertEqual(first.size(), 4);
    Test.assertEqual(first[0], 25.0);

    var fifty = PoolLength.choices(50.0);
    Test.assertEqual(fifty.size(), 4);
    Test.assertEqual(fifty[0], 50.0);
    Test.assertEqual(fifty[1], 25.0);

    // A custom pool heads the list, before the four presets.
    var custom = PoolLength.choices(17.0);
    Test.assertEqual(custom.size(), 5);
    Test.assertEqual(custom[0], 17.0);
    return true;
}

(:test)
function poolLengthRefusesWhatNoPickerGives(logger as Logger) as Boolean {
    Test.assert(PoolLength.valid(25.0) == 25.0);
    Test.assert(PoolLength.valid(null) == null);
    Test.assert(PoolLength.valid(5.0) == null);
    Test.assert(PoolLength.valid(250.0) == null);
    Test.assert(PoolLength.valid(25) == null);
    Test.assert(PoolLength.valid("25") == null);
    return true;
}
