import FouleeHealth
import FouleeDomain
import Foundation
import Testing

/// A CoreMotion that does what the test says, including changing its mind.
///
/// Shared by every suite that needs one, because there is exactly one thing
/// worth faking here and two copies of it would drift. It exists at all for a
/// hard reason: `CMMotionActivityManager.isActivityAvailable()` is `false` on
/// every simulator, so through real CoreMotion neither the probe's retry (issue
/// #248) nor the live detection (issue #249) is reachable at all off a wrist.
final class FakeMotionSource {
    var isAvailable = false
    /// Flips availability on once this many reads have happened — a device
    /// whose capability only resolves after listening has already started.
    var becomesAvailableOnRead: Int?

    private(set) var reads = 0
    private(set) var opens = 0
    private(set) var closes = 0
    private var handler: (@Sendable (MotionActivityEstimate) -> Void)?

    var source: MotionActivityClient {
        MotionActivityClient(
            isAvailable: { [self] in
                reads += 1
                if let threshold = becomesAvailableOnRead, reads >= threshold { isAvailable = true }
                return isAvailable
            },
            openStream: { [self] handler in
                opens += 1
                self.handler = handler
            },
            closeStream: { [self] in
                closes += 1
                handler = nil
            }
        )
    }

    /// Deliver one estimate the way CoreMotion would.
    func deliver(_ estimate: MotionActivityEstimate) {
        handler?(estimate)
    }

    /// Whether anything is listening. A stream the source has closed delivers
    /// nothing, which is the difference between "detection stopped" and
    /// "detection is still running and just happens to be quiet".
    var isStreaming: Bool { handler != nil }
}

/// One estimate, spelled out. Defaults describe a confident reading that
/// asserts nothing, so each test states only what it is actually about.
func motionEstimate(
    startDate: Date,
    receivedAt: Date? = nil,
    confidence: MotionActivityConfidence = .high,
    walking: Bool = false,
    running: Bool = false
) -> MotionActivityEstimate {
    MotionActivityEstimate(
        startDate: startDate,
        receivedAt: receivedAt ?? startDate,
        confidence: confidence,
        walking: walking,
        running: running
    )
}

extension MotionActivityClient {
    /// A device with no motion hardware at all: available to nobody, opening
    /// nothing.
    ///
    /// The default for suites that are not about detection. Without it they
    /// would build the real `.live()` source, which on a simulator answers
    /// « unavailable » anyway — but only after a background retry loop has
    /// woken up thirty times per test.
    static let inert = MotionActivityClient(
        isAvailable: { false },
        openStream: { _ in },
        closeStream: {}
    )
}

/// Yield until `condition` holds, up to thirty seconds. A fixed sleep is what
/// makes a suite flaky; this one returns as soon as the behaviour appears and
/// only spends the full budget when it never does. Four seconds were not
/// enough on a CI runner busy with other simulators (#1096). It never sleeps
/// (#1077): it hands the actor back until the condition holds.
func waitUntil(
    _ condition: @MainActor () -> Bool,
    sourceLocation: SourceLocation = #_sourceLocation
) async {
    let deadline = ContinuousClock.now.advanced(by: .seconds(30))
    while !condition(), ContinuousClock.now < deadline {
        await Task.yield()
    }
    #expect(condition(), sourceLocation: sourceLocation)
}

/// A pedometer that does what the test says (issue #331). Exists for the same
/// reason as `FakeMotionSource`: no simulator reports a cadence.
final class FakePedometerSource {
    var isAvailable = false
    private(set) var opens = 0
    private(set) var closes = 0
    private(set) var openedFrom: Date?
    private var handler: (@Sendable (PedometerReading) -> Void)?

    var source: PedometerClient {
        PedometerClient(
            isRhythmAvailable: { [self] in isAvailable },
            openStream: { [self] start, handler in
                opens += 1
                openedFrom = start
                self.handler = handler
            },
            closeStream: { [self] in
                closes += 1
                handler = nil
            }
        )
    }

    /// Deliver one update the way CoreMotion would.
    func deliver(_ reading: PedometerReading) {
        handler?(reading)
    }

    var isStreaming: Bool { handler != nil }
}

extension PedometerClient {
    /// A device without a pedometer: available to nobody, opening nothing.
    /// The default for suites that are not about the cadence.
    static let inert = PedometerClient(
        isRhythmAvailable: { false },
        openStream: { _, _ in },
        closeStream: {}
    )
}
