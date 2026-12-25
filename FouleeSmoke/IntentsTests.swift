import AppIntentsTesting
import XCTest

/// The App Intents through the system's own paths (#1059): the system finds
/// each intent in the installed app by its identifier and runs it out of
/// process, as Siri, Raccourcis, the widget and the control do. An intent
/// renamed or dropped from the app fails here (« does not expose any AppIntent
/// named … »).
///
/// `StartOutingIntent` is left out: running it starts a real outing in the
/// app, and AppIntentsTesting checks nothing of an intent it does not run.
@available(iOS 27, *)
@MainActor
final class IntentsTests: XCTestCase {
    private let definitions = IntentDefinitions(bundleIdentifier: "com.eno33.foulee")

    /// The system learns the app's intents when the app first launches: on a
    /// fresh install they are « not present » until then.
    override func setUp() async throws {
        try await super.setUp()
        let app = launchInCaptureMode()
        app.terminate()
    }

    /// « J'ai bu un verre », the widget's and the control's button. Without
    /// Santé's permission it answers with a dialog rather than a glass; either
    /// way it runs to its end.
    func testLogWaterRuns() async throws {
        try await run("LogWaterIntent")
    }

    /// « Où j'en suis aujourd'hui ».
    func testTodayStatusRuns() async throws {
        try await run("TodayStatusIntent")
    }

    /// Runs the intent `name` once the system knows the app's intents. It
    /// reads them some time after the first launch, with nothing to wait on:
    /// a run that comes first fails with « com.eno33.foulee is not present ».
    /// That failure alone is tried again, a minute at most; any other, and
    /// that one past the minute, fails the test as it is.
    ///
    /// The one `catch` of the suite: the framework tells « not yet » only by
    /// throwing, and the test is the boundary that decides what it means.
    private func run(_ name: String) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(60))
        while true {
            do {
                try await definitions.intents[name].makeIntent().run()
                return
            } catch where Self.isNotIndexedYet(error) && ContinuousClock.now < deadline {
                try await Task.sleep(for: .seconds(1))
            }
        }
    }

    private static func isNotIndexedYet(_ error: any Error) -> Bool {
        "\(error) \(error.localizedDescription)".contains("is not present")
    }
}
