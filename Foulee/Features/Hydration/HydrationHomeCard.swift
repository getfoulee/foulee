import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Gates the hydration card on the home behind the user's preference and wires
/// the "J'ai bu" tap to the store. Split out of `TodayScreen` to keep that
/// view's body small. Also surfaces the store's write problems: a denied
/// `dietaryWater` authorization (banner + link to Santé) or a failed save —
/// without them the card silently stays at 0 and "J'ai bu" looks broken.
struct HydrationHomeCard: View {
    let preferences: UserPreferences
    @Bindable var store: HydrationStore

    @Environment(\.colorScheme) private var colorScheme
    @Dependency(\.date) private var date

    var body: some View {
        if preferences.hydrationEnabled {
            VStack(spacing: 8) {
                if store.writeDenied {
                    DegradedBanner(state: .waterWriteDenied)
                } else if store.lastError != nil {
                    failureBanner
                }
                // Re-read every minute: the rhythm moves with the clock even
                // when nothing is drunk (#353).
                TimelineView(.everyMinute) { _ in
                    HydrationCard(
                        intakeML: store.intakeML,
                        goalML: preferences.hydrationGoalML,
                        glassML: preferences.hydrationGlassML,
                        pace: pace,
                        onDrink: { milliliters in Task { await store.logGlass(ml: milliliters) } },
                        onOpen: { store.isDetailShown = true }
                    )
                }
            }
            .sheet(isPresented: $store.isDetailShown) {
                HydrationScreen(preferences: preferences, store: store) { store.isDetailShown = false }
                    .preferredColorScheme(colorScheme)
            }
        }
    }

    /// Read from the app's clock rather than the timeline's, so a pinned clock
    /// (tests, captures) is the one the rhythm follows.
    private var pace: HydrationPace {
        HydrationPace.evaluate(
            intakeML: store.intakeML,
            goalML: preferences.hydrationGoalML,
            glassML: preferences.hydrationGlassML,
            window: HydrationPace.Window(start: preferences.hydrationWindowStart, end: preferences.hydrationWindowEnd),
            now: date.now
        )
    }

    /// The last "J'ai bu" write failed for another reason — say so instead of
    /// letting the glass vanish. Cleared on the next successful log.
    private var failureBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: FouleeIcon.warning)
                .font(.system(size: 14))
                .foregroundStyle(FouleeColor.warning)
            Text("Verre non enregistré — réessaie")
                .font(FouleeFont.caption)
                .foregroundStyle(FouleeColor.secondaryText)
            Spacer(minLength: 0)
        }
        .padding(12)
        .fouleeGlass(cornerRadius: FouleeRadius.inner)
    }
}
