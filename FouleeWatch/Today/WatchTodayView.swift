import Combine
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Watch home: today's streak + key numbers, and the "Démarrer" CTA. Replaces
/// the old bare idle screen so the watch is useful at a glance, not only
/// mid-session.
///
/// « Démarrer » is pinned to the bottom (ADR 0008) while the rest scrolls: it
/// is what the screen is for, and it used to come after everything else.
///
/// The CTA names the sport it starts, the last one (#743); « Autre sport »,
/// the secondary action, closes the scroll (ADR 0008). The steps tile carries
/// the footprints glyph — a step count, not a walking figure (#222).
struct WatchTodayView: View {
    let store: WatchTodayStore
    var errorMessage: String?
    /// What « Démarrer » starts.
    var sport: SessionActivity = .walking
    var onStart: () -> Void
    var onChooseSport: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                streakHero
                statsGrid
                if store.hydrationEnabled { WatchHydrationCard(store: store) }
                if !store.isLoading, !store.hasPhoneSync { syncHint }
                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption2)
                        .foregroundStyle(FouleeColor.stop)
                        .multilineTextAlignment(.center)
                }
                WatchOtherSportButton(choose: onChooseSport)
            }
            .padding(.horizontal, 2)
        }
        .pinnedAction { WatchStartButton(sport: sport, start: onStart) }
        .task {
            store.startObserving()
            await store.load()
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchSyncReceived)) { _ in
            Task { await store.load() }
        }
        .onReceive(NotificationCenter.default.publisher(for: HydrationNotification.actionHandled)) { _ in
            // A glass logged from the hydration banner — re-read so the card
            // and its haptic reflect it.
            Task { await store.load() }
        }
    }

    private var streakHero: some View {
        VStack(spacing: 2) {
            HStack(spacing: 6) {
                Image(systemName: FouleeIcon.flame)
                    .scaledSystemFont(size: 20, weight: .bold)
                    .foregroundStyle(FouleeColor.flame)
                Text(verbatim: StreakText.figure(store.streak, isAtLeast: store.streakIsAtLeast))
                    .scaledNumericFont(size: 34, weight: .bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("j")
                    .scaledSystemFont(size: 16, weight: .semibold)
                    .foregroundStyle(.secondary)
            }
            Text("série")
                .scaledSystemFont(size: 12)
                .foregroundStyle(.secondary)
        }
        // « 12 j série » read as written says neither « jours » nor what the
        // figure counts (issue #600).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenStreakText(days: store.streak, isAtLeast: store.streakIsAtLeast))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var statsGrid: some View {
        // One column at the accessibility sizes: two cut « / 10 000 pas » to
        // « / 10 000… » on a 40 mm (issue #600).
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: count)
        return LazyVGrid(columns: columns, spacing: 8) {
            // Steps + minutes show progress toward the phone-synced goals,
            // like the hydration card does; distance/calories have no goal.
            stat(.steps, value: Double(store.steps), goal: Double(store.stepsGoal))
            stat(.minutes, value: Double(store.minutes), goal: Double(store.minutesGoal))
            stat(.distance, value: store.distanceKm)
            stat(.calories, value: Double(store.calories))
        }
        // Same tiles, same size, before Health has answered (#915): no zeros
        // that turn into figures, no jump.
        .redacted(reason: store.hasHealthFigures ? [] : .placeholder)
    }

    /// One VoiceOver element per tile, its figures in words: « 8 240 pas sur
    /// 10 000 pas », « 4,2 kilomètres » (issue #600).
    private func stat(_ metric: MetricID, value: Double, goal: Double? = nil) -> some View {
        MetricTile(
            title: nil,
            value: metric.formatted(value),
            detail: goal.map { "/ \(metric.formatted($0)) \(metric.unit)" } ?? metric.unit,
            icon: metric.glyph,
            tint: metric.tint,
            shape: .card,
            size: .small,
            speech: .spoken(label: goal.map { metric.spokenText(value, goal: $0) } ?? metric.spokenText(value), value: nil)
        )
        .padding(8)
        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// No payload ever received from the phone — explain why the streak and
    /// hydration card are missing instead of hiding them silently.
    private var syncHint: some View {
        Text("Ouvre Foulée sur ton iPhone pour synchroniser")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
    }
}

/// « Démarrer » and the sport it starts. Named rather than inline so a test
/// can find where the home puts it: pinned, outside the scroll (ADR 0008).
struct WatchStartButton: View {
    var sport: SessionActivity
    var start: () -> Void

    var body: some View {
        Button(action: start) {
            Label {
                VStack(spacing: 0) {
                    Text("Démarrer")
                        .font(.headline)
                    Text(verbatim: sport.label)
                        .font(.caption2)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            } icon: {
                Image(systemName: sport.icon)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color("AccentColor"))
        .accessibilityLabel(Text("Démarrer : \(sport.label)"))
    }
}

/// « Autre sport » (#743): the secondary action, at the end of the scroll
/// (ADR 0008). Named so a test can tap it.
struct WatchOtherSportButton: View {
    var choose: () -> Void

    var body: some View {
        Button("Autre sport", systemImage: FouleeIcon.otherSport, action: choose)
            .font(.footnote)
            .padding(.top, 4)
    }
}
