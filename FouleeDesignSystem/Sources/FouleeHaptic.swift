import FouleeDomain
import SwiftUI

/// One haptic vocabulary (#919): the same moment feels the same on the iPhone
/// and the watch. `.start` and `.stop` only play on the watch, so the iPhone
/// marks them with impacts of the same weight.
nonisolated public enum FouleeHaptic {
    /// A session's change.
    public static func feedback(for change: SessionChange) -> SensoryFeedback {
        #if os(watchOS)
        switch change {
        case .start, .resume: .start
        case .pause: .stop
        case .end: .stop
        }
        #else
        switch change {
        case .start: .impact(weight: .medium)
        case .resume: .impact(weight: .light)
        case .pause: .impact(weight: .light)
        case .end: .impact(weight: .heavy)
        }
        #endif
    }

    /// Something saved or done: a routine, a merge, a reminder put off.
    public static let success = SensoryFeedback.success
    /// An action that did not go through.
    public static let error = SensoryFeedback.error
}

extension View {
    /// The haptic of each change of `phase` (#919).
    public func sessionHaptics(_ phase: SessionPhase) -> some View {
        sensoryFeedback(trigger: phase) { old, new in
            new.change(from: old).map(FouleeHaptic.feedback(for:))
        }
    }
}
