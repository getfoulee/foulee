import FouleeDesignSystem
import FouleeDomain
import Foundation
import SwiftUI
import Testing
import WidgetKit

/// The widgets as drawn (#728): the Home Screen sizes light, dark and at
/// Dynamic Type XXL, the Lock Screen ones once. Outside WidgetKit a view
/// cannot read its family, so it is handed through `drawnWidgetFamily`.
@MainActor
@Suite("Widget snapshots", .enabled(if: Snapshot.isComparable(), "No widget references for this iOS: run with SNAPSHOT_RECORD=1"))
struct WidgetSnapshotTests {
    /// A fixed day for every figure that is not a « Il y a » stamp, on the hour.
    private let day = Date(timeIntervalSinceReferenceDate: 819_000_000)
    /// The « Il y a » stamp is a `.relative` text the system resolves against
    /// its own clock when it draws, whatever a test injects: read the moment
    /// before, it says « Il y a 0 s » (or « 1 s », one glyph, well inside the
    /// tolerance) on every run.
    private let fetchedAt = Date.now // swiftlint:disable:this real_clock_in_tests

    /// The size of each family drawn, in points, as on a 6.1" iPhone.
    private static func size(of family: WidgetFamily) -> CGSize {
        switch family {
        case .systemMedium: CGSize(width: 364, height: 170)
        case .accessoryCircular: CGSize(width: 72, height: 72)
        case .accessoryRectangular: CGSize(width: 172, height: 76)
        case .accessoryInline: CGSize(width: 250, height: 26)
        default: CGSize(width: 170, height: 170)
        }
    }

    private func check(_ view: some View, _ name: String, _ family: WidgetFamily, look: Snapshot.Look) throws {
        let size = Self.size(of: family)
        // The Home Screen's container is the night gradient; the Lock
        // Screen draws its accessories over the wallpaper, black here.
        let background = family.isAccessory ? AnyShapeStyle(Color.black) : AnyShapeStyle(FouleeColor.nightGradient)
        let drawn = view
            .environment(\.drawnWidgetFamily, family)
            .frame(width: size.width, height: size.height)
            .background(background)
        try Snapshot.check(drawn, named: "\(name)-\(family.snapshotName)", size: size, look: family.isAccessory ? .dark : look)
    }

    @Test("Statistique, steps against their goal", arguments: Snapshot.Look.all)
    func stat(_ look: Snapshot.Look) throws {
        try check(StatWidgetView(entry: statEntry), "stat", .systemSmall, look: look)
    }

    @Test("Statistique on the Lock Screen", arguments: [WidgetFamily.accessoryCircular, .accessoryRectangular, .accessoryInline])
    func statLockScreen(_ family: WidgetFamily) throws {
        try check(StatWidgetView(entry: statEntry), "stat", family, look: .dark)
    }

    @Test("Aujourd'hui, the two rings", arguments: Snapshot.Look.all)
    func today(_ look: Snapshot.Look) throws {
        try check(TodayProgressView(entry: todayEntry), "today", .systemSmall, look: look)
    }

    @Test("Aujourd'hui on the Lock Screen", arguments: [WidgetFamily.accessoryCircular, .accessoryRectangular])
    func todayLockScreen(_ family: WidgetFamily) throws {
        try check(TodayProgressView(entry: todayEntry), "today", family, look: .dark)
    }

    @Test("Série, small and medium", arguments: Snapshot.Look.all)
    func streak(_ look: Snapshot.Look) throws {
        let entry = StreakEntry(date: day, streak: 12)
        try check(StreakWidgetView(entry: entry), "streak", .systemSmall, look: look)
        try check(StreakWidgetView(entry: entry), "streak", .systemMedium, look: look)
    }

    @Test("Hydratation", arguments: Snapshot.Look.all)
    func hydration(_ look: Snapshot.Look) throws {
        let entry = HydrationEntry(date: day, waterML: 900, goalML: 2_000, enabled: true)
        try check(HydrationWidgetView(entry: entry), "hydration", .systemSmall, look: look)
    }

    @Test("Ta journée, minutes left before the slot", arguments: Snapshot.Look.all)
    func dayWidget(_ look: Snapshot.Look) throws {
        let snapshot = WidgetSnapshot(
            steps: 4_218, stepsGoal: 6_000, minutes: 14, minutesGoal: 20,
            distanceKm: 3.1, calories: 180, streak: 12,
            hydrationEnabled: true,
            // An hour after `day`, whatever the time zone: `day` is on the hour.
            walkWindowMinutes: Calendar.current.component(.hour, from: day) * 60 + 60,
            weatherText: "8° · Pluie",
            weatherSky: .rain,
            startActivity: .walking
        )
        try check(DayWidgetView(entry: DayEntry(date: day, snapshot: snapshot, fetchedAt: fetchedAt)), "day", .systemMedium, look: look)
    }

    @Test("Ta journée, the goal met")
    func dayWidgetDone() throws {
        let snapshot = WidgetSnapshot(
            steps: 7_480, stepsGoal: 6_000, minutes: 32, minutesGoal: 20,
            distanceKm: 5.4, calories: 310, streak: 12
        )
        let view = DayWidgetView(entry: DayEntry(date: day, snapshot: snapshot, fetchedAt: fetchedAt))
        try check(view, "day-done", .systemMedium, look: .light)
    }

    private var statEntry: StatEntry {
        StatEntry(date: day, metric: .steps, value: 8_240, goal: 10_000, fetchedAt: fetchedAt)
    }

    private var todayEntry: TodayEntry {
        TodayEntry(date: day, steps: 4_218, stepsGoal: 6_000, minutes: 14, minutesGoal: 20, fetchedAt: fetchedAt)
    }
}

private extension WidgetFamily {
    var isAccessory: Bool {
        [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains(self)
    }

    var snapshotName: String {
        switch self {
        case .systemSmall: "small"
        case .systemMedium: "medium"
        case .accessoryCircular: "circular"
        case .accessoryRectangular: "rectangular"
        case .accessoryInline: "inline"
        default: "other"
        }
    }
}
