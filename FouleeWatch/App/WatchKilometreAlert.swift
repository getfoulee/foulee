import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import WatchKit

/// Each kilometre, announced (issue #382): a tap on the wrist, and the
/// kilometre that just ended shown in place on « Séance » (#1180) for as long
/// as `shown` holds it. The pager says it aloud (`SessionCues`).
///
/// Attached over every page, because a kilometre is crossed whatever page is
/// on screen, most often with the wrist down, which is what the haptic is for.
/// Only kilometres run on foot are announced (`announcedSplits`), and those
/// are the sports whose « Séance » page shows the kilometre: the other pages
/// get the tap and the voice.
struct WatchKilometreAlertModifier: ViewModifier {
    let splits: [KilometreSplit]
    @Binding var shown: KilometreSplit?

    /// Long enough to raise the wrist after the tap and read the kilometre,
    /// with the pace and the heart staying in view.
    private let shownFor: Duration = .seconds(8)

    func body(content: Content) -> some View {
        content
            // Only a kilometre crossed while the screen is up: `onChange` skips
            // the value the session opens with. Several crossed in one late
            // reading show only the last — the one just run.
            .onChange(of: splits.last) { _, latest in
                guard let latest else { return }
                shown = latest
                // Spaced from a change of sport's haptic (#1177).
                Task { await WatchHaptics.shared.play(.notification) }
            }
            .task(id: shown?.kilometre) {
                guard shown != nil else { return }
                try? await Task.sleep(for: shownFor)
                if !Task.isCancelled { shown = nil }
            }
    }
}

extension View {
    /// Announce each new kilometre of `splits` (issue #382): `shown` holds it
    /// while « Séance » shows it in place (#1180).
    func kilometreAlert(_ splits: [KilometreSplit], shown: Binding<KilometreSplit?>) -> some View {
        modifier(WatchKilometreAlertModifier(splits: splits, shown: shown))
    }
}
