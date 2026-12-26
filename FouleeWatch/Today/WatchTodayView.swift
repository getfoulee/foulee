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
/// the secondary action, closes the scroll (ADR 0008) and is also in the top
/// bar (#1330), reached without scrolling past the figures. The steps tile
/// carries the footprints glyph — a step count, not a walking figure (#222).
struct WatchTodayView: View {
    let store: WatchTodayStore
    /// Why the last start failed, just above « Démarrer » (#1322): at the end
    /// of the scroll, under the tiles and the water, nobody saw it.
    var failure: FailureNotice?
    /// What « Démarrer » starts.
    var sport: SessionActivity = .walking
    /// A start under way, still asking Santé (#1322).
    var isStarting = false
    var onStart: () -> Void
    var onChooseSport: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        // A stack only for its top bar: the home pushes nothing.
        NavigationStack {
            content
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        WatchOtherSportShortcut(choose: onChooseSport)
                    }
                }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 10) {
                streakHero
                statsGrid
                if store.hydrationEnabled { WatchHydrationCard(store: store) }
                if !store.isLoading, !store.hasPhoneSync { syncHint }
                WatchOtherSportButton(choose: onChooseSport)
            }
            .padding(.horizontal, 2)
        }
        .pinnedAction {
            VStack(spacing: 4) {
                if let failure { WatchStartError(notice: failure) }
                WatchStartButton(sport: sport, isStarting: isStarting, start: onStart)
            }
        }
        .task {
            store.startObserving()
            await store.load()
        }
        // An app left open shows the morning's figures at 6 pm, and the day
        // before's after midnight: read again when it comes back to the
        // front with figures older than `reloadInterval`, and when the day
        // changes with the screen on.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await store.reloadIfIdle() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            Task { await store.reloadIfIdle() }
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
            Text("d'affilée")
                .scaledSystemFont(size: 12)
                .foregroundStyle(.secondary)
        }
        // « 12 j d'affilée » read as written says neither « jours » nor what the
        // figure counts (issue #600).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenStreakText(days: store.streak, isAtLeast: store.streakIsAtLeast))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: FouleeRadius.chip, style: .continuous))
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
        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: FouleeRadius.chip, style: .continuous))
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
///
/// While Santé is asked and the session opens it says « Démarrage… » beside
/// a spinner and ignores a second touch (#1322): the wait used to show
/// nothing at all.
struct WatchStartButton: View {
    var sport: SessionActivity
    var isStarting = false
    var start: () -> Void

    var body: some View {
        Button(action: start) {
            Label {
                VStack(spacing: 0) {
                    title
                        .font(.headline)
                    Text(verbatim: sport.label)
                        .font(.caption2)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            } icon: {
                if isStarting {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: sport.icon)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color("AccentColor"))
        .disabled(isStarting)
        .handGestureShortcut(.primaryAction)
        .accessibilityLabel(isStarting ? Text("Démarrage : \(sport.label)") : Text("Démarrer : \(sport.label)"))
    }

    private var title: Text {
        isStarting ? Text("Démarrage…") : Text("Démarrer")
    }
}

/// Why the last start failed, on top of « Démarrer » (#1322), on its own
/// dark backing so it reads over the scroll beneath: what to do, then
/// HealthKit's reason on one small line (#1301).
struct WatchStartError: View {
    var notice: FailureNotice

    var body: some View {
        VStack(spacing: 1) {
            Text(verbatim: notice.message)
                .foregroundStyle(FouleeColor.stop)
                .lineLimit(4)
            if let detail = notice.shownDetail {
                Text(verbatim: detail)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .font(.caption2)
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .background(.black, in: RoundedRectangle(cornerRadius: FouleeRadius.chip, style: .continuous))
    }
}

/// « Autre sport » in the top bar (#1330): the system's round button, the
/// glyph alone, so the sports are one tap away from the first glance. Named
/// so a test can tap it.
struct WatchOtherSportShortcut: View {
    var choose: () -> Void

    var body: some View {
        Button("Autre sport", systemImage: FouleeIcon.otherSport, action: choose)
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
