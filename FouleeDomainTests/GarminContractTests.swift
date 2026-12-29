import Foundation
import Testing
@testable import FouleeDomain

/// The messages exchanged with the Garmin app, against the cases every Foulée
/// app shares. They come from getfoulee/garmin, copied under
/// `FouleeDomainTests/References/Garmin/`: change them there first.
@Suite("Garmin contract")
struct GarminContractTests {
    private final class BundleToken {}

    /// One shared case. `expected` is `nil` for a message refused whole.
    private struct Case {
        let name: String
        let message: Any
        let expected: Any?
        /// The app on the sending side writes this message exactly so.
        let isWritten: Bool
    }

    private struct Contract {
        /// The phone's clock when it reads the messages.
        let now: Date
        let cases: [Case]
    }

    private func document(_ name: String) throws -> [String: Any] {
        let url = try #require(
            Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json", subdirectory: "References/Garmin"),
            "no FouleeDomainTests/References/Garmin/\(name).json"
        )
        let content = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        return try #require(content as? [String: Any])
    }

    private func contract(_ name: String) throws -> Contract {
        let shared = try document(name)
        let items = try #require(shared["cases"] as? [[String: Any]])
        try #require(!items.isEmpty)
        let cases = try items.map { item in
            // Both keys are always there: a misspelt one must not read as a refusal.
            let message = try #require(item["message"])
            let expected = try #require(item["expected"])
            return Case(
                name: item["name"] as? String ?? "",
                message: message,
                expected: expected is NSNull ? nil : expected,
                isWritten: item["writtenByPhone"] as? Bool ?? false
            )
        }
        return Contract(now: Date(timeIntervalSince1970: shared["now"] as? Double ?? 0), cases: cases)
    }

    /// `read` holds the keys and values of `item.expected`, no more, no less.
    private func expect(_ read: [String: Any]?, matches item: Case) {
        let expected = item.expected as? NSDictionary
        #expect(read.map { NSDictionary(dictionary: $0) } == expected, "\(item.name)")
    }

    private func orNull(_ value: Any?) -> Any {
        value ?? NSNull()
    }

    @Test("Every shared snapshot reads as agreed")
    func snapshots() throws {
        for item in try contract("snapshot").cases {
            let snapshot = GarminDailySnapshot.decode(item.message)
            expect(snapshot.map { [
                "steps": $0.steps,
                "distanceCm": $0.distanceCm,
                "activeMinutes": $0.activeMinutes,
                "activeMinutesVigorous": $0.activeMinutesVigorous,
                "calories": $0.calories,
                "readAt": $0.timestamp.timeIntervalSince1970,
                "dayStart": orNull($0.watchDayStart?.timeIntervalSince1970),
                "generation": $0.generation,
            ] }, matches: item)
        }
    }

    @Test("Every shared session state reads as agreed")
    func sessions() throws {
        for item in try contract("session").cases {
            let state = GarminSessionState.decode(item.message)
            expect(state.map { [
                "sport": $0.activity.rawValue,
                "sentAt": $0.sentAt.timeIntervalSince1970,
                "elapsed": $0.sentAt.timeIntervalSince($0.outingStartedAt),
                "distanceM": $0.distanceMeters,
                "steps": $0.steps,
                "heartRate": orNull($0.heartRate),
                "state": $0.phase.rawValue,
            ] }, matches: item)
        }
    }

    @Test("Every shared summary reads as agreed")
    func summaries() throws {
        let shared = try contract("summary")
        for item in shared.cases {
            let summary = GarminSessionSummary.decode(item.message, now: shared.now)
            expect(summary.map { [
                "sport": $0.activity.rawValue,
                "start": $0.startedAt.timeIntervalSince1970,
                "end": $0.endedAt.timeIntervalSince1970,
                "duration": $0.durationSeconds,
                "distanceM": $0.distanceMeters,
                "ascentM": $0.ascentMeters,
                "descentM": $0.descentMeters,
                "steps": $0.steps,
                "route": $0.route.map { [$0.latitude, $0.longitude] },
            ] }, matches: item)
        }
    }

    @Test("Every shared glass reads as agreed")
    func glasses() throws {
        let shared = try contract("water")
        for item in shared.cases {
            let glass = GarminWaterGlass.decode(item.message, now: shared.now)
            expect(glass.map { [
                "id": $0.id,
                "at": $0.loggedAt.timeIntervalSince1970,
                "ml": $0.milliliters,
            ] }, matches: item)
        }
    }

    @Test("The phone's state is written as the watch expects it")
    func sync() throws {
        let written = try contract("sync").cases.filter(\.isWritten)
        try #require(!written.isEmpty)
        for item in written {
            let message = try #require(item.message as? [String: Any])
            let payload = try WatchSyncPayload(
                streak: #require(message["streak"] as? Int),
                minutesGoal: #require(message["minutesGoal"] as? Int),
                stepsGoal: #require(message["stepsGoal"] as? Int),
                hydrationEnabled: #require(message["water"] as? Bool),
                hydrationGoalML: #require(message["waterGoalML"] as? Int),
                hydrationGlassML: #require(message["glassML"] as? Int),
                activityMode: #require((message["mode"] as? String).flatMap(ActivityMode.init(rawValue:)))
            )
            #expect(
                NSDictionary(dictionary: GarminPhoneSync.message(from: payload)) == NSDictionary(dictionary: message),
                "\(item.name)"
            )
        }
    }

    @Test("The phone's command is written as the watch expects it")
    func command() throws {
        let written = try contract("command").cases.filter(\.isWritten)
        try #require(!written.isEmpty)
        for item in written {
            let message = try #require(item.message as? [String: Any])
            #expect(NSDictionary(dictionary: GarminSessionCommand.stop) == NSDictionary(dictionary: message), "\(item.name)")
        }
    }

    @Test("Garmin's numbers name the sports as agreed, and the watch records the ones the phone knows")
    func sports() throws {
        let items = try #require(document("sports")["cases"] as? [[String: Any]])
        var recorded: Set<SportID> = []
        for item in items {
            let garmin = try GarminSport(
                sport: #require(item["sport"] as? Int),
                subSport: #require(item["subSport"] as? Int)
            )
            let sport = SportID(garmin: garmin)
            #expect(sport?.rawValue == item["expected"] as? String, "\(garmin)")
            if item["writtenByWatch"] as? Bool == true, let sport {
                #expect(sport.descriptor.garmin == garmin, "\(sport)")
                recorded.insert(sport)
            }
        }
        #expect(recorded == Set(SportID.allCases.filter { $0.descriptor.garmin != nil }))
    }
}
