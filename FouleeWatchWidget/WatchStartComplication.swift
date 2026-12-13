import FouleeDomain
import SwiftUI
import WidgetKit

/// « Démarrer » on the watch face (#1050): the sport the app's « Démarrer »
/// starts, one tap away. The tap opens the app, which starts it.
struct WatchStartComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WatchComplicationKind.start, provider: WatchStartProvider()) { entry in
            WatchStartView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
                .widgetURL(WatchStartLink.url)
        }
        .configurationDisplayName("Démarrer")
        .description("Démarre ton dernier sport en un appui.")
        .supportedFamilies([.accessoryCircular, .accessoryInline, .accessoryCorner])
    }
}

nonisolated struct WatchStartEntry: TimelineEntry, Sendable {
    let date: Date
    let activity: SessionActivity
}

nonisolated struct WatchStartProvider: TimelineProvider {
    func placeholder(in context: Context) -> WatchStartEntry {
        WatchStartEntry(date: .now, activity: .walking)
    }

    func getSnapshot(in context: Context, completion: @escaping (WatchStartEntry) -> Void) {
        completion(Self.entry())
    }

    /// No schedule: the app reloads it when the last sport changes.
    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchStartEntry>) -> Void) {
        completion(Timeline(entries: [Self.entry()], policy: .never))
    }

    private static func entry() -> WatchStartEntry {
        WatchStartEntry(date: .now, activity: SportChoice.synced(from: WatchSyncStore.sharedDefaults).activity)
    }
}

struct WatchStartView: View {
    let entry: WatchStartEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Label("Démarrer \(entry.activity.label)", systemImage: entry.activity.icon)
        case .accessoryCorner:
            Image(systemName: entry.activity.icon)
                .font(.title3)
                .widgetLabel("Démarrer")
                .accessibilityLabel(Text("Démarrer \(entry.activity.label)"))
        default:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: entry.activity.icon)
                    .font(.title3.weight(.semibold))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Démarrer \(entry.activity.label)"))
        }
    }
}
