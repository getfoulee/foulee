import AppIntents
import FouleeDesignSystem
import FouleeDomain
import FouleeHealth
import FouleeIntents
import SwiftUI
import WidgetKit

/// « Ta journée » (#1216, maquette `docs/design/iphone`, « Widget »): the two
/// rings and when they were read, what is left of the day's minutes with the
/// window and the weather the home's top card gives, then « Démarrer » — the
/// Control Center's intent (#606) — and a glass of water when hydration is
/// on. Once the goal is met: « Bravo », the minutes and the streak, over the
/// same buttons, since a second outing and a glass stay possible.
struct DayWidget: Widget {
    static let kind = WidgetKind.day

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: DayProvider()) { entry in
            DayWidgetView(entry: entry)
                .lockScreenPrivacy()
                .containerBackground(FouleeColor.nightGradient, for: .widget)
        }
        .configurationDisplayName("Ta journée")
        .description("Ce qu'il te reste à faire aujourd'hui, et de quoi démarrer une séance.")
        .supportedFamilies([.systemMedium])
    }
}

nonisolated struct DayEntry: TimelineEntry, Sendable {
    let date: Date
    let snapshot: WidgetSnapshot
}

/// The snapshot the app writes with Santé's live counters over it, as the
/// neighbouring widgets read it, so two of them side by side agree. One entry
/// a quarter of an hour so the window's countdown moves and a forecast grown
/// old leaves.
nonisolated struct DayProvider: TimelineProvider {
    func placeholder(in context: Context) -> DayEntry {
        DayEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) {
        completion(DayEntry(date: .now, snapshot: (SharedStore.read() ?? .placeholder).zeroedIfStale()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
        let box = UncheckedSendableBox(completion)
        Task {
            let snapshot = await WidgetLiveMetrics.freshSnapshot()
            let timeline = CountersTimeline.make(now: .now, snapshot: snapshot, every: 15 * 60)
            box.value(Timeline(
                entries: timeline.slots.map { DayEntry(date: $0.date, snapshot: $0.value) },
                policy: .after(timeline.reloadAt)
            ))
        }
    }
}

struct DayWidgetView: View {
    let entry: DayEntry

    private var snapshot: WidgetSnapshot { entry.snapshot }
    private var minutesLeft: Int { max(snapshot.minutesGoal - snapshot.minutes, 0) }
    private var isGoalMet: Bool { snapshot.minutesGoal > 0 && minutesLeft == 0 }
    /// The forecast while it is young enough to describe the sky.
    private var weather: (text: String, sky: WeatherSky?)? { snapshot.currentWeather(at: entry.date) }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(spacing: 6) {
                rings
                    .frame(width: 76, height: 76)
                FreshnessStamp(measuredAt: snapshot.writtenAt)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            VStack(alignment: .leading, spacing: 6) {
                summary
                Spacer(minLength: 0)
                buttons
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(4)
        .onWidgetNight()
    }

    private var rings: some View {
        ZStack {
            WidgetRing(progress: progress(snapshot.steps, snapshot.stepsGoal), lineWidth: 10, gradient: FouleeColor.accentGradientOnNight)
            WidgetRing(
                progress: progress(snapshot.minutes, snapshot.minutesGoal), lineWidth: 10,
                gradient: FouleeColor.activityGradientOnNight, accentable: false
            )
            .padding(13)
        }
        .accessibilityHidden(true)
    }

    private func progress(_ value: Int, _ goal: Int) -> Double {
        goal > 0 ? min(Double(value) / Double(goal), 1) : 0
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(isGoalMet ? "Bravo, \(snapshot.minutes) min d'activité" : "Encore \(minutesLeft) min d'activité")
                .font(FouleeFont.headline)
                .foregroundStyle(FouleeColor.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .lockScreenFigure()
            if isGoalMet {
                if snapshot.streak > 0 {
                    Label("\(snapshot.streak) jours d'affilée", systemImage: FouleeIcon.flame)
                        .font(FouleeFont.caption.weight(.semibold))
                        .foregroundStyle(FouleeColor.secondaryText)
                        .lockScreenFigure()
                }
            } else if departure != nil || weather != nil {
                detail
                    .font(FouleeFont.caption)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// « Départ dans 25 min · 8° · Ensoleillé », the sky's symbol before the
    /// weather as on the home's top card (#1310).
    private var detail: some View {
        HStack(spacing: 4) {
            if let departure {
                Text(verbatim: weather == nil ? departure : "\(departure) ·")
                    .layoutPriority(1)
            }
            if let weather {
                if let sky = weather.sky {
                    Image(systemName: sky.glyph)
                        .accessibilityHidden(true)
                }
                Text(weather.text)
            }
        }
    }

    /// « Départ dans 25 min » before the time slot, « C'est l'heure de
    /// bouger » from its start to its end, and nothing once it has passed
    /// or without one: what the home's top card says.
    private var departure: String? {
        switch snapshot.slotMoment(at: entry.date) {
        case .ahead(let minutes): String(localized: "Départ dans \(durationText(minutes: minutes))")
        case .open: String(localized: "C'est l'heure de bouger")
        case .passed, nil: nil
        }
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button(intent: StartOutingIntent()) {
                Label(startTitle, systemImage: FouleeIcon.play)
                    .font(FouleeFont.subheadline.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(FouleeColor.buttonGradient, in: Capsule())
                    .foregroundStyle(FouleeColor.onAction)
            }
            .buttonStyle(.plain)
            if snapshot.hydrationEnabled {
                Button(intent: LogWaterIntent()) {
                    Image(systemName: FouleeIcon.water)
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 38, height: 36)
                        .background(FouleeColor.controlFill, in: Capsule())
                        .foregroundStyle(FouleeColor.water)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("J'ai bu un verre")
            }
        }
    }

    /// « Démarrer · Marche » with the sport the app would start: the last
    /// one (#743, #1230), or the mode from a snapshot written before it.
    private var startTitle: String {
        if let activity = snapshot.startActivity {
            return String(localized: "Démarrer · \(activity.label)")
        }
        return switch snapshot.activityMode {
        case .walking: String(localized: "Démarrer · Marche")
        case .running: String(localized: "Démarrer · Course")
        case .both: String(localized: "Démarrer")
        }
    }
}
