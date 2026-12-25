import AppIntents
import FouleeDesignSystem
import FouleeIntents
import FouleeHealth
import FouleeDomain
import SwiftUI
import WidgetKit

/// Today's water intake vs goal as a single teal ring. The small and
/// rectangular families carry a "+1 verre" button (`LogWaterIntent`) so a
/// glass can be logged without opening the app; the rest of the surface deep
/// links to the home's hydration card (`foulee://hydration`). Reads the shared
/// snapshot (no HealthKit → works on the Lock Screen).
struct HydrationWidget: Widget {
    static let kind = WidgetKind.hydration

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: HydrationProvider()) { entry in
            HydrationWidgetView(entry: entry)
                .lockScreenPrivacy()
                .containerBackground(FouleeColor.nightGradient, for: .widget)
                .widgetURL(URL(string: "foulee://hydration"))
        }
        .configurationDisplayName("Hydratation")
        .description("Ton eau bue du jour, par rapport à ton objectif.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .systemSmall])
    }
}

nonisolated struct HydrationEntry: TimelineEntry, Sendable {
    let date: Date
    let waterML: Int
    let goalML: Int
    let enabled: Bool

    static let placeholder = HydrationEntry(date: .now, waterML: 0, goalML: 2_000, enabled: true)
}

nonisolated struct HydrationProvider: TimelineProvider {
    func placeholder(in context: Context) -> HydrationEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (HydrationEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HydrationEntry>) -> Void) {
        // Live HealthKit when unlocked, snapshot fallback when locked. Water
        // also pushes instantly via background delivery; this daytime cadence
        // keeps the ring fresh between drinks without burning the budget.
        // The water alone: this widget draws no other counter.
        let box = UncheckedSendableBox(completion)
        Task {
            let snapshot = await WidgetLiveMetrics.freshWater()
            let timeline = CountersTimeline.make(now: .now, snapshot: snapshot)
            box.value(Timeline(
                entries: timeline.slots.map { slot in
                    HydrationEntry(
                        date: slot.date, waterML: slot.value.waterML,
                        goalML: slot.value.waterGoalML, enabled: slot.value.hydrationEnabled
                    )
                },
                policy: .after(timeline.reloadAt)
            ))
        }
    }

    private func entry() -> HydrationEntry {
        let snapshot = (SharedStore.read() ?? .placeholder).zeroedIfStale()
        return HydrationEntry(
            date: .now, waterML: snapshot.waterML,
            goalML: snapshot.waterGoalML, enabled: snapshot.hydrationEnabled
        )
    }
}

struct HydrationWidgetView: View {
    @Environment(\.widgetFamily) private var systemFamily
    @Environment(\.drawnWidgetFamily) private var drawnFamily
    private var family: WidgetFamily { drawnFamily ?? systemFamily }
    let entry: HydrationEntry
    /// The locale the figures are written in: the app's, a picture's own in
    /// the snapshot tests. The water's unit is its system's.
    var locale: Locale = .app
    private var units: UnitSystem { UnitSystem(locale: locale) }
    private var hydration: String { hydrationText(intakeML: entry.waterML, goalML: entry.goalML, units: units, locale: locale) }

    private var progress: Double {
        entry.goalML > 0 ? min(Double(entry.waterML) / Double(entry.goalML), 1) : 0
    }

    var body: some View {
        Group {
            if entry.enabled {
                activeView
            } else {
                disabledView
            }
        }
        .onWidgetNight()
    }

    /// The button families summarise their figures inside, so the button
    /// stays its own element; the others are a single one.
    @ViewBuilder private var activeView: some View {
        switch family {
        case .accessoryRectangular: rectangularView
        case .systemSmall: smallView
        case .accessoryCircular: circularView.widgetSummary(summaryLabel, value: spokenIntake)
        default: inlineView.widgetSummary(summaryLabel, value: spokenIntake)
        }
    }

    private var summaryLabel: Text { Text("Hydratation") }

    /// « 0,9 litre sur 2,0 »: « 0,9 / 2,0 L » reads its slash (issue #601).
    private var spokenIntake: String {
        spokenHydrationText(intakeML: entry.waterML, goalML: entry.goalML)
    }

    /// Shown when the user hasn't turned hydration on: a muted drop inviting
    /// them to enable it, instead of an empty ring that reads as "0 % done".
    @ViewBuilder private var disabledView: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: FouleeIcon.waterOutline).font(.system(size: 13, weight: .semibold))
            }
        case .accessoryRectangular:
            Label("Hydratation à activer", systemImage: FouleeIcon.waterOutline)
                .font(FouleeFont.footnote.weight(.semibold))
        case .systemSmall:
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: FouleeIcon.waterOutline)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(FouleeColor.secondaryText)
                Text("Hydratation").font(FouleeFont.subheadline.weight(.bold)).foregroundStyle(FouleeColor.ink)
                Text("Active-la dans Foulée")
                    .font(FouleeFont.caption2).foregroundStyle(FouleeColor.secondaryText)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(14)
        default:
            Label("Hydratation à activer", systemImage: FouleeIcon.waterOutline)
        }
    }

    private var circularView: some View {
        ZStack {
            AccessoryWidgetBackground()
            ring(lineWidth: 5)
                .padding(3)
            Image(systemName: FouleeIcon.water).font(.system(size: 11, weight: .bold))
        }
    }

    private var rectangularView: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                ring(lineWidth: 4).frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Label(hydration, systemImage: FouleeIcon.water)
                        .lockScreenFigure()
                    Text("\(Int((progress * 100).rounded()).percentText()) de l'objectif")
                        .lockScreenFigure()
                }
                .font(FouleeFont.caption.weight(.semibold))
            }
            .widgetSummary(summaryLabel, value: spokenIntake)
            Spacer(minLength: 0)
            rectangularAddButton
        }
    }

    /// Compact "+1 verre" for the Lock Screen: icon over the glass size, so it
    /// stays legible in the tight rectangular slot.
    private var rectangularAddButton: some View {
        addGlassButton { glassML in
            VStack(spacing: 0) {
                Image(systemName: FouleeIcon.water).font(.system(size: 11, weight: .bold))
                Text("+\(glassML)").font(FouleeFont.caption2.weight(.bold))
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private var inlineView: some View {
        Label(hydration, systemImage: FouleeIcon.water)
            .lockScreenFigure()
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                ring(lineWidth: 9)
                Image(systemName: FouleeIcon.water)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(FouleeColor.water)
                    .widgetAccentable()
            }
            .frame(width: 60, height: 60)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: volumeText(millilitres: entry.waterML, units: units, locale: locale))
                    .font(FouleeFont.numeric(size: 17))
                    .foregroundStyle(FouleeColor.ink)
                    .lockScreenFigure()
                Text("sur \(volumeText(millilitres: entry.goalML, units: units, locale: locale))")
                    .font(FouleeFont.caption2)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .lockScreenFigure()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetSummary(summaryLabel, value: spokenIntake)
        .overlay(alignment: .bottomTrailing) { smallAddButton }
        .padding(14)
    }

    private var smallAddButton: some View {
        addGlassButton { glassML in
            Label(String("+\(servingText(millilitres: glassML, units: units, locale: locale))"), systemImage: FouleeIcon.water)
                .font(FouleeFont.caption2.weight(.bold))
                .foregroundStyle(FouleeColor.ink)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(FouleeColor.controlFill, in: Capsule())
                // Laid over the figures' corner: at a large text size it would
                // cover « sur 2,0 L », so it stops growing past the default.
                .dynamicTypeSize(...DynamicTypeSize.large)
        }
    }

    /// The « J'ai bu » button around `label`, which draws the user's glass
    /// size. That size is mirrored into the shared snapshot by the app — the
    /// widget process can't read the app's `UserDefaults.standard` — and read
    /// once for the drawing and VoiceOver: « J'ai bu un verre, 250
    /// millilitres », where the glyph and « +250 » said neither what the
    /// button does nor in what unit (issue #601).
    private func addGlassButton(@ViewBuilder _ label: (Int) -> some View) -> some View {
        let glassML = WaterGlass.milliliters(from: SharedStore.read())
        return Button(intent: LogWaterIntent()) { label(glassML) }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(LogWaterIntent.title))
            .accessibilityValue(Text(spokenMillilitresText(glassML)))
    }

    private func ring(lineWidth: CGFloat) -> some View {
        WidgetRing(progress: progress, lineWidth: lineWidth, gradient: FouleeColor.waterGradient)
    }
}
