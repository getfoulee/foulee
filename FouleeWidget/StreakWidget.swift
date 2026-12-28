import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import WidgetKit

/// iPhone widget showing the current streak. Supports the three Lock
/// Screen accessory families (matches what we already ship on the Watch)
/// plus the two most useful Home Screen sizes (`.systemSmall` and
/// `.systemMedium`).
///
/// Wires its own `StreakSnapshotProvider` (the Watch target has a separate
/// `StreakProvider` reading `WatchSyncStore`). Both read a value the app
/// pushes, with a reload, whenever it changes: their own timeline only wakes
/// them at midnight, when the day turns (#1482). The streak is checked against
/// that day: a snapshot written before yesterday says nothing of it, and the
/// widget then draws « – » and « Ouvre Foulée » rather than a figure a missed
/// day may have ended.
/// Reads the current streak from the snapshot the app writes to the app group
/// (no HealthKit in the widget, so it still works while the phone is locked).
nonisolated struct StreakSnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        completion(entries()[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        completion(Timeline(entries: entries(), policy: .after(WidgetRefresh.nextMidnight(after: .now))))
    }

    private func entries(now: Date = .now) -> [StreakEntry] {
        // No snapshot yet is a new install: a streak of 0, known.
        guard let snapshot = SharedStore.read()?.zeroedIfStale() else { return [StreakEntry(date: now, streak: 0)] }
        let streak = snapshot.knownStreak()
        let entry = StreakEntry(
            date: now,
            streak: streak ?? 0,
            activityMode: snapshot.activityMode,
            isAtLeast: snapshot.streakIsAtLeast,
            isKnown: streak != nil,
            isPaused: !snapshot.isGoalMet && snapshot.pause?.covers(now) == true
        )
        return entry.entries(inDangerFrom: StreakRisk.start(
            streak: entry.streak, isGoalMet: snapshot.isGoalMet, activeDays: snapshot.activeDays,
            pause: snapshot.pause, now: now
        ))
    }
}

struct StreakWidget: Widget {
    static let kind = WidgetKind.streak

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: StreakSnapshotProvider()) { entry in
            StreakWidgetView(entry: entry)
                .lockScreenPrivacy()
                .containerBackground(FouleeColor.nightGradient, for: .widget)
        }
        .configurationDisplayName("Jours d'affilée")
        // Gallery text is compile-time: it cannot follow the activity
        // preference, so it has to be true for a walker *and* a runner
        // (issue #222). "bougé" is the one verb that covers both, and it is
        // also what the streak actually counts — active minutes, whatever
        // produced them.
        .description("Le nombre de jours d'affilée où tu as bougé.")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline,
            .systemSmall,
            .systemMedium
        ])
    }
}

struct StreakWidgetView: View {
    /// The activity figure, following the user's mode exactly as the app's own
    /// Today ring does (issue #222): the snapshot in the app group carries
    /// `activityMode`, written by the same pass that publishes it to the Watch.
    /// A walker keeps `figure.walk` — the glyph this widget always showed —
    /// and only a runner gets a runner.
    private var activityIcon: String { entry.activityMode.icon }

    @Environment(\.widgetFamily) private var systemFamily
    @Environment(\.drawnWidgetFamily) private var drawnFamily
    private var family: WidgetFamily { drawnFamily ?? systemFamily }
    let entry: StreakEntry

    var body: some View {
        // The medium size summarises only its figure: the tagline and the
        // encouragement beside it read as written.
        Group {
            if family == .systemMedium {
                systemMediumView
            } else {
                compactView.widgetSummary(spokenStreak)
            }
        }
        .onWidgetNight()
    }

    @ViewBuilder private var compactView: some View {
        switch family {
        case .accessoryCircular: accessoryCircularView
        case .accessoryRectangular: accessoryRectangularView
        case .systemSmall: systemSmallView
        default: accessoryInlineView
        }
    }

    /// « 12 jours d'affilée » (issue #601): the flame, the bare « 12 » and « j »
    /// were three elements, and « j » is read as a letter.
    private var spokenStreak: Text {
        entry.isKnown ? Text(entry.spokenText) : Text("Série à vérifier, ouvre Foulée")
    }

    private var flame: String { FouleeIcon.streak(entry) }

    /// « 12 », or the app's dash for a streak nothing vouches for.
    private var figure: String { entry.isKnown ? entry.figure : unknownFigureText }

    // MARK: - Lock Screen (accessory families)

    private var accessoryCircularView: some View {
        VStack(spacing: 0) {
            Image(systemName: flame)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(FouleeColor.flame)
                .widgetAccentable()
            Text(verbatim: figure)
                .font(FouleeFont.numeric(size: 22))
                .lockScreenFigure()
            Text("j")
                .font(FouleeFont.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private var accessoryRectangularView: some View {
        HStack(spacing: 8) {
            Image(systemName: flame)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(FouleeColor.flame)
                .widgetAccentable()
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.isKnown ? entry.daysText : figure)
                    .font(FouleeFont.numeric(size: 18))
                    .lockScreenFigure()
                Text(caption)
                    .font(FouleeFont.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var accessoryInlineView: some View {
        Label(entry.isKnown ? entry.inARowText : String(localized: "Ouvre Foulée"), systemImage: flame)
            .lockScreenFigure()
    }

    // MARK: - Home Screen (system families)

    private var systemSmallView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: activityIcon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(FouleeColor.ink)
                Spacer()
                Image(systemName: flame)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(FouleeColor.flame)
                    .widgetAccentable()
            }
            Spacer(minLength: 4)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: figure)
                    .font(FouleeFont.numeric(size: 56))
                    .foregroundStyle(FouleeColor.ink)
                    .lockScreenFigure()
                Text(daysInARow)
                    .font(FouleeFont.caption.weight(.semibold))
                    .foregroundStyle(FouleeColor.secondaryText)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var systemMediumView: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: flame)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(FouleeColor.flame)
                    .widgetAccentable()
                Spacer(minLength: 0)
                Text(verbatim: figure)
                    .font(FouleeFont.numeric(size: 56))
                    .foregroundStyle(FouleeColor.ink)
                    .lockScreenFigure()
                Text(daysInARow)
                    .font(FouleeFont.caption.weight(.semibold))
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            .widgetSummary(spokenStreak)
            Rectangle()
                .fill(FouleeColor.trackOnInk)
                .frame(width: 1)
            VStack(alignment: .leading, spacing: 6) {
                Label("Foulée", systemImage: activityIcon)
                    .font(FouleeFont.footnote.weight(.semibold))
                    .foregroundStyle(FouleeColor.ink)
                Text("Bouge un peu, chaque jour.")
                    .font(FouleeFont.caption2)
                    .foregroundStyle(FouleeColor.secondaryText)
                Spacer(minLength: 0)
                Text(streakCopy)
                    .font(FouleeFont.footnote.weight(.medium))
                    .foregroundStyle(FouleeColor.ink)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Beside the figure on the Lock Screen.
    private var caption: LocalizedStringResource {
        guard entry.isKnown else { return "Ouvre Foulée" }
        if entry.isPaused { return "En pause" }
        return entry.isAtRisk ? "À sauver ce soir" : "d'affilée · Foulée"
    }

    /// Under the big figure, which it does not repeat: a catalog plural must
    /// show its number, hence two strings.
    private var daysInARow: LocalizedStringResource {
        guard entry.isKnown else { return "Ouvre Foulée" }
        if entry.isPaused { return "En pause" }
        if entry.isAtRisk { return "À sauver ce soir" }
        return entry.streak == 1 ? "jour d'affilée" : "jours d'affilée"
    }

    private var streakCopy: LocalizedStringResource {
        guard entry.isKnown else { return "Ta série se recompte à l'ouverture." }
        if entry.isPaused { return "Tes jours d'affilée t'attendent." }
        if entry.isAtRisk { return "Bouge un peu ce soir pour garder ta série." }
        return switch entry.streak {
        case 0: "C'est l'occasion de démarrer une suite de jours."
        case 1...4: "Continue, le rythme se prend."
        case 5...13: "Belle constance — garde le cap."
        default: "Tu tiens un sacré rythme. Bravo."
        }
    }
}

/// The kit keeps WidgetKit out (#818): the extension declares the entry.
nonisolated extension StreakEntry: @retroactive TimelineEntry {
    public var relevance: TimelineEntryRelevance? { TimelineEntryRelevance(score: relevanceScore) }
}
