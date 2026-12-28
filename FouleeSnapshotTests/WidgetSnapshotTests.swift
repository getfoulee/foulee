import FouleeDesignSystem
import FouleeDomain
import Foundation
import SwiftUI
import Testing
import WidgetKit

/// Outside the suites of this folder, which a system without references
/// skips whole.
@Test("This iOS has snapshot references")
func snapshotReferencesExist() {
    Snapshot.requireReferences()
}

/// The widgets as drawn (#728): the Home Screen sizes at the default text size
/// and at Dynamic Type XXL, the Lock Screen ones once. Outside WidgetKit a
/// view cannot read its family, so it is handed through `drawnWidgetFamily`.
@MainActor
@Suite("Widget snapshots", .enabled(if: Snapshot.isComparable(), "No widget references for this iOS: run with SNAPSHOT_RECORD=1"))
struct WidgetSnapshotTests {
    /// A fixed day for every figure that is not a « Il y a » stamp, on the hour.
    private let day = Date(timeIntervalSinceReferenceDate: 819_000_000)
    /// The « Il y a » stamp is a `.relative` text the system resolves against
    /// its own clock when it draws, whatever a test injects. Taken 2 h 14 min
    /// and 30 s before, it reads the same for the half minute a test has to
    /// draw, where one taken now read « 0 s » or « 1 s » from run to run.
    private let measuredAt = Date.now.addingTimeInterval(-(2 * 3_600 + 14 * 60 + 30)) // swiftlint:disable:this real_clock_in_tests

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

    private func check(
        _ view: some View,
        _ name: String,
        _ family: WidgetFamily,
        look: Snapshot.Look,
        locale: Locale = Snapshot.french
    ) throws {
        let size = Self.size(of: family)
        // The Home Screen's container is the night gradient; the Lock
        // Screen draws its accessories over the wallpaper, black here.
        let background = family.isAccessory ? AnyShapeStyle(Color.black) : AnyShapeStyle(FouleeColor.nightGradient)
        let drawn = view
            .environment(\.drawnWidgetFamily, family)
            .frame(width: size.width, height: size.height)
            .background(background)
        try Snapshot.check(
            drawn, named: "\(name)-\(family.snapshotName)", size: size, look: family.isAccessory ? .dark : look, locale: locale
        )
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

    /// A snapshot written before yesterday: no figure, « Ouvre Foulée ».
    @Test(
        "Série, a streak nothing vouches for",
        arguments: [WidgetFamily.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]
    )
    func streakUnknown(_ family: WidgetFamily) throws {
        let entry = StreakEntry(date: day, streak: 0, isKnown: false)
        try check(StreakWidgetView(entry: entry), "streak-unknown", family, look: .light)
    }

    /// From 18:00 on an active day whose goal is not met (#758).
    @Test(
        "Série, in danger tonight",
        arguments: [WidgetFamily.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]
    )
    func streakAtRisk(_ family: WidgetFamily) throws {
        let entry = StreakEntry(date: day, streak: 12, isAtRisk: true)
        try check(StreakWidgetView(entry: entry), "streak-at-risk", family, look: .light)
    }

    @Test("Série, paused", arguments: [WidgetFamily.accessoryRectangular, .systemSmall, .systemMedium])
    func streakPaused(_ family: WidgetFamily) throws {
        let entry = StreakEntry(date: day, streak: 12, isPaused: true)
        try check(StreakWidgetView(entry: entry), "streak-paused", family, look: .light)
    }

    @Test("Hydratation", arguments: Snapshot.Look.all)
    func hydration(_ look: Snapshot.Look) throws {
        let entry = HydrationEntry(date: day, waterML: 900, goalML: 2_000, enabled: true)
        try check(HydrationWidgetView(entry: entry), "hydration", .systemSmall, look: look)
    }

    /// The two figures a widget writes with a unit, in a region that counts
    /// in miles and fluid ounces (#1676): 4.2 km is 2.6 mi, 900 ml of 2 L is
    /// 30 of 68 fl oz. On the Lock Screen's line, which holds the figure and
    /// its unit and no other word: the pictures are drawn in the test host,
    /// which has the app's English and not the widgets', so a sentence of
    /// theirs would stay French beside American figures.
    @Test("Statistique and Hydratation in an American region")
    func americanUnits() throws {
        let american = Snapshot.american
        let distance = StatEntry(date: day, metric: .distance, value: 4.2, goal: 0, measuredAt: measuredAt)
        try check(StatWidgetView(entry: distance, locale: american), "stat-distance-us", .accessoryInline, look: .dark, locale: american)
        let water = HydrationEntry(date: day, waterML: 900, goalML: 2_000, enabled: true)
        try check(HydrationWidgetView(entry: water, locale: american), "hydration-us", .accessoryInline, look: .dark, locale: american)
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
            startActivity: .walking,
            writtenAt: measuredAt,
            weatherAt: day.addingTimeInterval(-600)
        )
        try check(DayWidgetView(entry: DayEntry(date: day, snapshot: snapshot)), "day", .systemMedium, look: look)
    }

    /// Three hours after the forecast was written: the slot alone, and no
    /// « Il y a » under figures whose date nobody recorded.
    @Test("Ta journée, a forecast grown old")
    func dayWidgetOldWeather() throws {
        let snapshot = WidgetSnapshot(
            steps: 4_218, stepsGoal: 6_000, minutes: 14, minutesGoal: 20,
            distanceKm: 3.1, calories: 180, streak: 12,
            walkWindowMinutes: Calendar.current.component(.hour, from: day) * 60 + 60,
            weatherText: "8° · Pluie",
            weatherSky: .rain,
            startActivity: .walking,
            weatherAt: day.addingTimeInterval(-3 * 3_600)
        )
        try check(DayWidgetView(entry: DayEntry(date: day, snapshot: snapshot)), "day-old-weather", .systemMedium, look: .light)
    }

    /// « Bravo » over the buttons, which stay: a second outing and a glass
    /// of water remain possible.
    @Test("Ta journée, the goal met")
    func dayWidgetDone() throws {
        let snapshot = WidgetSnapshot(
            steps: 7_480, stepsGoal: 6_000, minutes: 32, minutesGoal: 20,
            distanceKm: 5.4, calories: 310, streak: 12,
            hydrationEnabled: true,
            startActivity: .walking,
            writtenAt: measuredAt
        )
        let view = DayWidgetView(entry: DayEntry(date: day, snapshot: snapshot))
        try check(view, "day-done", .systemMedium, look: .light)
    }

    // MARK: - « Masquer les chiffres », iPhone locked (#717)

    /// `view` as a locked iPhone draws it, « Masquer les chiffres » on.
    private func locked(_ view: some View) -> some View {
        view.redacted(reason: .privacy).environment(\.hidesFiguresWhenLocked, true)
    }

    @Test("Statistique, locked", arguments: [WidgetFamily.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    func statLocked(_ family: WidgetFamily) throws {
        try check(locked(StatWidgetView(entry: statEntry)), "stat-locked", family, look: .light)
    }

    @Test("Aujourd'hui, locked", arguments: [WidgetFamily.systemSmall, .accessoryCircular, .accessoryRectangular])
    func todayLocked(_ family: WidgetFamily) throws {
        try check(locked(TodayProgressView(entry: todayEntry)), "today-locked", family, look: .light)
    }

    @Test(
        "Série, locked",
        arguments: [WidgetFamily.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]
    )
    func streakLocked(_ family: WidgetFamily) throws {
        try check(locked(StreakWidgetView(entry: StreakEntry(date: day, streak: 12))), "streak-locked", family, look: .light)
    }

    @Test("Hydratation, locked", arguments: [WidgetFamily.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    func hydrationLocked(_ family: WidgetFamily) throws {
        let entry = HydrationEntry(date: day, waterML: 900, goalML: 2_000, enabled: true)
        try check(locked(HydrationWidgetView(entry: entry)), "hydration-locked", family, look: .light)
    }

    @Test("Ta journée, locked")
    func dayLocked() throws {
        let snapshot = WidgetSnapshot(
            steps: 4_218, stepsGoal: 6_000, minutes: 14, minutesGoal: 20,
            distanceKm: 3.1, calories: 180, streak: 12,
            hydrationEnabled: true,
            startActivity: .walking,
            writtenAt: measuredAt
        )
        try check(locked(DayWidgetView(entry: DayEntry(date: day, snapshot: snapshot))), "day-locked", .systemMedium, look: .light)
    }

    /// Locked with the switch off: the figures stay, as before the switch.
    @Test("Statistique, locked, figures shown")
    func lockedWithoutTheSwitch() throws {
        try check(StatWidgetView(entry: statEntry).redacted(reason: .privacy), "stat", .systemSmall, look: .light)
    }

    private var statEntry: StatEntry {
        StatEntry(date: day, metric: .steps, value: 8_240, goal: 10_000, measuredAt: measuredAt)
    }

    private var todayEntry: TodayEntry {
        TodayEntry(date: day, steps: 4_218, stepsGoal: 6_000, minutes: 14, minutesGoal: 20, measuredAt: measuredAt)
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
