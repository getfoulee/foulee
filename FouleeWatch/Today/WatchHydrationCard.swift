import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The hydration card: intake against the goal, and « J'ai bu ».
///
/// Extracted from `WatchTodayView` so the home and the session's own hydration
/// page draw the same card rather than two that drift (issue #281). It is one
/// view over one store, so « J'ai bu » behaves identically wherever it is
/// tapped — which matters, because the interesting tap is the one that happens
/// mid-outing.
struct WatchHydrationCard: View {
    let store: WatchTodayStore

    var body: some View {
        VStack(spacing: 6) {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: FouleeIcon.water)
                        .scaledSystemFont(size: 13, weight: .bold)
                        .foregroundStyle(FouleeColor.water)
                    Text(verbatim: hydrationText(intakeML: store.waterML, goalML: store.hydrationGoalML))
                        .scaledNumericFont(size: 15, weight: .semibold)
                    Spacer()
                }
                ProgressView(value: progress).tint(FouleeColor.water)
            }
            // One element, read as the iPhone's card says it: « 0,9 / 2 L »
            // came out as « 0,9 barre oblique 2 L », then a bare percentage
            // (issue #600).
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Hydratation")
            .accessibilityValue(spokenHydrationText(intakeML: store.waterML, goalML: store.hydrationGoalML))
            if store.waterDenied {
                // Writing water was denied — a dead "J'ai bu" button would be
                // indistinguishable from a sync bug.
                Text("Autorise l'eau dans Santé")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Button {
                    Task { await store.logGlass() }
                } label: {
                    Label("J'ai bu", systemImage: FouleeIcon.water)
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(FouleeColor.water)
                // Greyed from the tap until Santé answers (#1327): a second tap
                // used to log a second glass.
                .disabled(store.glassWrite != nil)
                if let glassML = store.undoableGlassML {
                    undoRow(glassML)
                }
            }
            if let hydrationError = store.hydrationError {
                Text(hydrationError)
                    .font(.caption2)
                    .foregroundStyle(FouleeColor.stop)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(8)
        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: FouleeRadius.chip, style: .continuous))
        // Felt at the tap, not when Santé answers (#1327).
        .sensoryFeedback(trigger: store.glassWrite) { _, write in
            switch write {
            case .adding: .increase
            case .removing: .decrease
            case nil: nil
            }
        }
        .sensoryFeedback(.error, trigger: store.hydrationError) { _, error in error != nil }
        .onChange(of: store.undoableGlassML) { _, glassML in
            guard let glassML else { return }
            AccessibilityNotification.Announcement(confirmation(glassML)).post()
        }
        .animation(.easeOut(duration: 0.2), value: store.undoableGlassML)
    }

    /// « Verre noté : +250 ml » and « Annuler », for five seconds after a
    /// glass (#1327): a glass logged by mistake is taken back in one tap.
    private func undoRow(_ glassML: Int) -> some View {
        VStack(spacing: 4) {
            Text(confirmation(glassML))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                Task { await store.undoGlass() }
            } label: {
                Text("Annuler")
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(store.glassWrite != nil)
            .accessibilityLabel("Annuler le verre")
        }
        .transition(.opacity)
    }

    /// The answer Siri and the control give, said the same way here.
    private func confirmation(_ glassML: Int) -> String {
        WaterLogOutcome.logged(milliliters: glassML).dialog
    }

    private var progress: Double {
        guard store.hydrationGoalML > 0 else { return 0 }
        return min(Double(store.waterML) / Double(store.hydrationGoalML), 1)
    }
}
