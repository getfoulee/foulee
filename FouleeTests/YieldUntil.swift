import Foundation

/// Yield until `condition` holds, up to thirty seconds (#1077): returns as
/// soon as it does, and never sleeps for real.
@MainActor
func yieldUntil(_ condition: () -> Bool) async {
    let deadline = ContinuousClock.now.advanced(by: .seconds(30))
    while !condition(), ContinuousClock.now < deadline {
        await Task.yield()
    }
}
