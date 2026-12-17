import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import WatchKit

extension View {
    /// Buzzes ten seconds before the end of the rest and at the end, when it
    /// hands back to the store, which then waits for the next set (#994) even
    /// between two batches from HealthKit.
    ///
    /// On the pager, not on « Séance » (#1009): a page's task is cancelled
    /// when the person swipes to « Musique » or the `TabView` lets the page go,
    /// and the rest then ended in silence, against ADR 0028 D1.
    func restAlert(until restUntil: Date?, onEnd: @escaping () -> Void) -> some View {
        task(id: restUntil) {
            guard let restUntil else { return }
            let warning = restUntil.addingTimeInterval(-10).timeIntervalSinceNow
            if warning > 0 {
                guard (try? await Task.sleep(for: .seconds(warning))) != nil else { return }
                WKInterfaceDevice.current().play(.directionUp)
            }
            let end = restUntil.timeIntervalSinceNow
            if end > 0 {
                guard (try? await Task.sleep(for: .seconds(end))) != nil else { return }
            }
            WKInterfaceDevice.current().play(.notification)
            onEnd()
        }
    }
}

/// What the session's pages do with a strength session's sets (#876), handed
/// down from the store as one value.
struct WatchStrengthActions {
    var startSet: () -> Void = {}
    var finishSet: () -> Void = {}
    var takeRest: () -> Void = {}
    var switchExercise: (StrengthExerciseID?) -> Void = { _ in }
    var switchToNewExercise: (String) -> Void = { _ in }
    var endRest: () -> Void = {}
    var chooseRest: (RestDuration) -> Void = { _ in }
    var library: () -> StrengthExerciseLibrary = { StrengthExerciseLibrary() }
    var chooseExercise: (StrengthExerciseID?) -> Void = { _ in }
    var createExercise: (String) -> Void = { _ in }
    var enterSet: (_ reps: Int, _ loadKilograms: Double?) -> Void = { _, _ in }
    var skipExercise: () -> Void = {}
    var addSet: () -> Void = {}
    var setTarget: (_ reps: Int, _ loadKilograms: Double?) -> Void = { _, _ in }
    /// « Reprendre », pinned while the session is paused (#1330).
    var resume: () -> Void = {}
}

/// The rests on offer (#876): one tap chooses, the system's close button
/// keeps the one in place (ADR 0008).
struct WatchRestPicker: View {
    let current: RestDuration
    var onChoose: (RestDuration) -> Void

    var body: some View {
        List(RestDuration.presets, id: \.seconds) { rest in
            Button {
                onChoose(rest)
            } label: {
                HStack {
                    Text(rest.label())
                    Spacer()
                    if rest == current {
                        Image(systemName: FouleeIcon.check)
                            .foregroundStyle(SessionActivity.strength.tint)
                    }
                }
            }
            .accessibilityAddTraits(rest == current ? .isSelected : [])
        }
        .navigationTitle("Repos")
    }
}

/// What the session's pages do with an interval plan (#880).
struct WatchIntervalActions {
    var next: () -> Void = {}
    var refresh: () -> Void = {}
}
