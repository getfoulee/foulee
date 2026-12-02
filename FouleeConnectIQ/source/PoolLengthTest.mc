import Toybox.Lang;
import Toybox.Test;

(:test)
function poolLabelsNameMetresAndYards(logger as Logger) as Boolean {
    Test.assertEqual(PoolLength.label(25.0), "25 m");
    Test.assertEqual(PoolLength.label(100.0 / 3), "33 m");
    Test.assertEqual(PoolLength.label(22.86), "25 yd");
    Test.assertEqual(PoolLength.label(17.0), "17 m");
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
