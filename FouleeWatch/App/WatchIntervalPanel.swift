import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import WatchKit

/// The interval under way (#880), under the session's clock: the step in its
/// colour, what is left of it in large, the repetition, and « Suivant » for an
/// open step.
///
/// The last three seconds of a timed step are counted by the pager
/// (`intervalCountdown`), whatever page is up.
struct WatchIntervalPanel: View {
    let status: IntervalStatus
    var onNext: () -> Void

    var body: some View {
        if let step = status.step {
            VStack(spacing: 4) {
                Text(heading(step))
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(step.kind.tint)
                    .accessibilityAddTraits(.isHeader)
                remaining
                    .scaledNumericFont(size: 30, weight: .semibold)
                    .foregroundStyle(step.kind.tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if case .open? = status.remaining {
                    Button("Suivant", systemImage: FouleeIcon.skip, action: onNext)
                        .tint(step.kind.tint)
                        .handGestureShortcut(.primaryAction)
                }
            }
        } else {
            Label("Intervalles terminés", systemImage: FouleeIcon.check)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(FouleeColor.success)
        }
    }

    /// « EFFORT 3 / 8 », « ÉCHAUFFEMENT ».
    private func heading(_ step: IntervalStep) -> String {
        let kind = step.kind.label.uppercased()
        guard let repetition = step.repetition else { return kind }
        return "\(kind) \(repetition) / \(status.repeats)"
    }

    @ViewBuilder private var remaining: some View {
        switch status.remaining {
        case .time(let left)?:
            if let endsAt = status.endsAt {
                Text(timerInterval: Date.now...max(Date.now, endsAt), countsDown: true)
                    .accessibilityLabel(Text("Temps restant"))
                    .accessibilityValue(spokenDurationText(seconds: endsAt.timeIntervalSinceNow))
            } else {
                Text(shortDurationText(seconds: left))
                    .accessibilityLabel(Text("Temps restant"))
                    .accessibilityValue(spokenDurationText(seconds: left))
            }
        case .distance(let meters)?:
            Text(IntervalPlan.Goal.distance(meters: max(meters, 0)).label())
                .accessibilityLabel(Text("Distance restante"))
                // A goal is entered and written in metres, in every region.
                .accessibilityValue(spokenDistanceText(km: meters / 1_000, units: .metric))
        case .open?, nil:
            Text("Ouvert")
                .accessibilityLabel(Text("Étape ouverte, termine-la avec Suivant"))
        }
    }
}

extension View {
    /// Counts down the last three seconds of a timed step with a tap each,
    /// and hands back to the store at zero so the next step starts even
    /// between two batches from HealthKit.
    ///
    /// On the pager, not on « Séance », like the rest's alert (#1009): a
    /// page's task is cancelled when the person swipes to « Musique » or
    /// « Contrôles », and the step then ended without its taps.
    func intervalCountdown(until endsAt: Date?, onEnd: @escaping () -> Void) -> some View {
        task(id: endsAt) {
            guard let endsAt else { return }
            for second in [3.0, 2.0, 1.0] {
                let wait = endsAt.addingTimeInterval(-second).timeIntervalSinceNow
                if wait > 0 {
                    guard (try? await Task.sleep(for: .seconds(wait))) != nil else { return }
                    WKInterfaceDevice.current().play(.click)
                }
            }
            let end = endsAt.timeIntervalSinceNow
            if end > 0 {
                guard (try? await Task.sleep(for: .seconds(end))) != nil else { return }
            }
            onEnd()
        }
    }
}

extension IntervalStep.Kind {
    /// Effort in the heart rate's red, recovery in green, the rest neutral.
    var tint: Color {
        switch self {
        case .work: MetricPalette.heartRate
        case .recovery: FouleeColor.success
        case .warmUp, .coolDown: .secondary
        }
    }

    /// A start for an effort, a stop for a recovery: told apart on the wrist.
    var feedback: SensoryFeedback {
        switch self {
        case .work: .start
        case .recovery: .stop
        case .warmUp, .coolDown: .success
        }
    }
}
