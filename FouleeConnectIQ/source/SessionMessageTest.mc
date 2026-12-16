import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Test;

(:test)
function sessionMessageCarriesTheWholeSummary(logger as Logger) as Boolean {
    var message = SessionMessage.summary({
        :startedAt => 1760961600,
        :endedAt => 1760963700,
        :seconds => 1800,
        :meters => 2400,
        :ascent => 120,
        :descent => 115,
        :steps => 3100,
        :sport => SportCatalog.WALKING
    }, [4884000, 235000, 4884100, 235000] as Array<Number>);
    Test.assertEqual(message["t"] as Object, "summary");
    Test.assertEqual(message["v"] as Object, 2);
    Test.assertEqual(message["sport"] as Object, 11);
    Test.assertEqual(message["subSport"] as Object, 0);
    Test.assertEqual(message["start"] as Object, 1760961600);
    Test.assertEqual(message["end"] as Object, 1760963700);
    Test.assertEqual(message["duration"] as Object, 1800);
    Test.assertEqual(message["distanceM"] as Object, 2400);
    Test.assertEqual(message["ascentM"] as Object, 120);
    Test.assertEqual(message["descentM"] as Object, 115);
    Test.assertEqual(message["steps"] as Object, 3100);
    Test.assertEqual((message["route"] as Array<Number>).size(), 4);

    logger.debug("summary = " + message.toString());
    return true;
}

//! The pairs are `SportDescriptor.garmin` on the phone, number for number.
(:test)
function sessionMessageNamesEachSportWithGarminsNumbers(logger as Logger) as Boolean {
    var expected = [
        [11, 0], [1, 0], [17, 0], [1, 3], [10, 20], [62, 0], [10, 43], [15, 14], [4, 15], [1, 1], [5, 17]
    ] as Array<Array<Number>>;
    Test.assertEqual(expected.size(), SportCatalog.COUNT);
    for (var sport = 0; sport < SportCatalog.COUNT; sport += 1) {
        var message = SessionMessage.summary({
            :startedAt => 0, :endedAt => 0, :seconds => 0, :meters => 0, :ascent => 0, :descent => 0, :steps => 0,
            :sport => sport
        }, [] as Array<Number>);
        Test.assertEqual(message["sport"] as Object, expected[sport][0]);
        Test.assertEqual(message["subSport"] as Object, expected[sport][1]);
    }
    return true;
}

(:test)
function sessionStateCarriesTheWholeSession(logger as Logger) as Boolean {
    var message = SessionMessage.state({
        :startedAt => 1760961600,
        :endedAt => 1760962200,
        :seconds => 540,
        :meters => 900,
        :steps => 1200,
        :heartRate => 112,
        :sport => SportCatalog.RUNNING
    }, true, false);
    Test.assertEqual(message["t"] as Object, "session");
    Test.assertEqual(message["v"] as Object, 2);
    Test.assertEqual(message["sport"] as Object, 1);
    Test.assertEqual(message["subSport"] as Object, 0);
    Test.assertEqual(message["sent"] as Object, 1760962200);
    Test.assertEqual(message["elapsed"] as Object, 540);
    Test.assertEqual(message["distanceM"] as Object, 900);
    Test.assertEqual(message["steps"] as Object, 1200);
    Test.assertEqual(message["hr"] as Object, 112);
    Test.assertEqual(message["paused"] as Object, 1);
    Test.assertEqual(message["ended"] as Object, 0);

    logger.debug("session = " + message.toString());
    return true;
}

(:test)
function outboxKeepsTheNewestWithinCapacity(logger as Logger) as Boolean {
    Storage.deleteValue(Outbox.KEY_MESSAGES);
    for (var i = 0; i < Outbox.CAPACITY + 2; i += 1) {
        Outbox.enqueue({"start" => i});
    }
    Test.assertEqual(Outbox.load().size(), Outbox.CAPACITY);
    Test.assertEqual((Outbox.peek() as Dictionary)["start"] as Object, 2);

    // A message the phone did not get leaves the head alone.
    Outbox.dropHead({"start" => 7});
    Test.assertEqual((Outbox.peek() as Dictionary)["start"] as Object, 2);

    Outbox.dropHead(Outbox.peek() as Outbox.Message);
    Test.assertEqual((Outbox.peek() as Dictionary)["start"] as Object, 3);

    Storage.deleteValue(Outbox.KEY_MESSAGES);
    Test.assert(Outbox.peek() == null);
    return true;
}

(:test)
function outboxKeepsTheNewestSummaries(logger as Logger) as Boolean {
    Storage.deleteValue(Outbox.KEY_MESSAGES);
    for (var i = 0; i < Outbox.SUMMARY_CAPACITY + 3; i += 1) {
        Outbox.enqueue({"t" => "summary", "start" => i, "route" => [1, 2] as Array<Number>});
        Outbox.enqueue({"t" => "water", "id" => i.format("%d")});
    }
    var messages = Outbox.load();
    var summaries = 0;
    for (var i = 0; i < messages.size(); i += 1) {
        if (messages[i].hasKey("route")) {
            summaries += 1;
        }
    }
    Test.assertEqual(summaries, Outbox.SUMMARY_CAPACITY);
    Test.assertEqual(messages.size(), Outbox.SUMMARY_CAPACITY + Outbox.SUMMARY_CAPACITY + 3);
    // The oldest summaries went, the first glass stayed.
    Test.assertEqual((Outbox.peek() as Dictionary)["t"] as Object, "water");

    Storage.deleteValue(Outbox.KEY_MESSAGES);
    return true;
}

(:test)
function waterMessageCarriesTheGlass(logger as Logger) as Boolean {
    var message = WaterMessage.glass(1760961600, 250, 42);
    Test.assertEqual(message["t"] as Object, "water");
    Test.assertEqual(message["v"] as Object, 1);
    Test.assertEqual(message["id"] as Object, "1760961600-42");
    Test.assertEqual(message["at"] as Object, 1760961600);
    Test.assertEqual(message["ml"] as Object, 250);
    return true;
}
