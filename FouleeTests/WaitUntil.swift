import Foundation
import Testing

// The one way the phone's and the watch's suites wait for work a task does
// (#1493). Compiled into both test targets, like `ViewTreeProbe`.

/// Yield until `condition` holds, thirty seconds at most, and record an issue
/// at the caller when it never does. It returns as soon as the behaviour
/// appears and never sleeps (#1077): it hands the actor back until the
/// condition holds. A bound in turns rather than time is what made suites
/// flaky on a busy CI runner (#1096). The deadline is measured, never read as
/// a date: no test result depends on it.
@discardableResult
func waitUntil(
    _ condition: () -> Bool,
    sourceLocation: SourceLocation = #_sourceLocation
) async -> Bool {
    let deadline = ContinuousClock.now.advanced(by: .seconds(30))
    while !condition(), ContinuousClock.now < deadline {
        await Task.yield()
    }
    let held = condition()
    #expect(held, "Still false after thirty seconds", sourceLocation: sourceLocation)
    return held
}

/// Hands the main actor back a fixed number of times, for the checks that
/// something did *not* happen: tasks already started get their turn before the
/// test asserts that they changed nothing. Never for a wait on something that
/// should happen — that is `waitUntil`'s.
func drainMainActor(turns: Int = 100) async {
    for _ in 0..<turns {
        await Task.yield()
    }
}
