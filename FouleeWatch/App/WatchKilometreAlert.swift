import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import WatchKit

/// Each kilometre, announced (issue #382): a tap on the wrist, and the
/// kilometre that just ended laid over the whole session.
///
/// Over every page, because a kilometre is crossed whatever page is on screen —
/// most often with the wrist down, which is what the haptic is for. It leaves
/// on its own after `shownFor`, or at a touch: the wearer glances, and the
/// session comes back without a gesture.
struct WatchKilometreAlertModifier: ViewModifier {
    let splits: [KilometreSplit]
    /// A walk or a run shows the kilometre in place, on « Séance » (#1180):
    /// no full screen, only the tap and the voice on the other pages.
    let inPlace: Bool
    @Binding var shown: KilometreSplit?

    /// Long enough to raise the wrist after the tap and read four figures; a
    /// little less in place, where the pace and the heart stay in view.
    private var shownFor: Duration { inPlace ? .seconds(8) : .seconds(10) }

    func body(content: Content) -> some View {
        content
            .overlay {
                if let shown, !inPlace {
                    WatchKilometreAlert(split: shown)
                        .onTapGesture { self.shown = nil }
                        .motionTransition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .animation(.easeOut(duration: 0.25), value: shown)
            // Only a kilometre crossed while the screen is up: `onChange` skips
            // the value the session opens with. Several crossed in one late
            // reading show only the last — the one just run.
            .onChange(of: splits.last) { _, latest in
                guard let latest else { return }
                shown = latest
                // Spaced from a change of sport's haptic (#1177).
                Task { await WatchHaptics.shared.play(.notification) }
                // Aloud too, when the iPhone's setting says so (#1051).
                Task { await WatchSpeech.say(latest.announcement) }
            }
            .task(id: shown?.kilometre) {
                guard shown != nil else { return }
                try? await Task.sleep(for: shownFor)
                if !Task.isCancelled { shown = nil }
            }
    }
}

extension View {
    /// Announce each new kilometre of `splits` (issue #382), in place on
    /// « Séance » for a walk or a run (#1180), `shown` while it is up.
    func kilometreAlert(_ splits: [KilometreSplit], inPlace: Bool, shown: Binding<KilometreSplit?>) -> some View {
        modifier(WatchKilometreAlertModifier(splits: splits, inPlace: inPlace, shown: shown))
    }
}

/// The kilometre just run: its time first, then how it was run.
struct WatchKilometreAlert: View {
    let split: KilometreSplit

    var body: some View {
        VStack(spacing: 4) {
            Text("Kilomètre \(split.kilometre)")
                .font(.headline)
                .foregroundStyle(MetricPalette.distance)
            Text(split.duration.walkClockText)
                .scaledNumericFont(size: 40, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if let pace = split.paceText {
                Text(pace)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            // Steps and cadence on one line, in the steps' colour: both count
            // the same thing, and the cadence already carries its unit.
            if let rhythmText {
                Text(rhythmText)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(MetricPalette.steps)
                    .monospacedDigit()
                    .padding(.top, 2)
            }
            if !split.activityText.isEmpty {
                Label(split.activityText, systemImage: split.activity?.icon ?? FouleeIcon.mixedCardio)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(split.activity?.tint ?? .secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(split.spokenText)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Touche pour revenir à la séance")
    }

    /// « 812 pas · 160 pas/min », or nothing when no step was counted (#1020).
    private var rhythmText: String? {
        guard split.steps > 0 else { return nil }
        return [String(localized: "\(split.steps.groupedText()) pas"), split.cadenceText].compactMap { $0 }.joined(separator: " · ")
    }
}
