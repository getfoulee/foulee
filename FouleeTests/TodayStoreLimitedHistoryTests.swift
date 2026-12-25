import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The home's streak against a Santé history opened only in part (#1055).
@Suite("TodayStore limited history")
struct TodayStoreLimitedHistoryTests {
    private static let instant = Date(timeIntervalSince1970: 1_716_984_000)

    /// Every day of the last `days` met, today included.
    private static func metEveryDay(_ days: Int) -> [DailyMinutes] {
        let today = Calendar.current.startOfDay(for: instant)
        return (0..<days).map { back in
            DailyMinutes(date: Calendar.current.date(byAdding: .day, value: -back, to: today) ?? today, minutes: 60)
        }
    }

    private func snapshot(historyStart: Date?, history: [DailyMinutes]) async throws -> TodaySnapshot {
        try await withDependencies {
            $0.date = .constant(Self.instant)
            $0.healthMetrics.dailyMinutes = { _ in history }
            $0.healthMetrics.historyStart = { historyStart }
        } operation: {
            let store = TodayStore(recap: RecapStore())
            store.apply(preferences: try Self.everyDay())
            await store.refresh()
            return try #require(store.snapshot)
        }
    }

    private static func everyDay() throws -> UserPreferences {
        let defaults = try #require(UserDefaults(suiteName: "TodayStoreLimitedHistoryTests"))
        defaults.removePersistentDomain(forName: "TodayStoreLimitedHistoryTests")
        let preferences = UserPreferences(defaults: defaults)
        preferences.activeDays = Set(Weekday.allCases)
        return preferences
    }

    @Test("A streak back to the first shared day reads « at least »")
    func streakReachesTheLimit() async throws {
        let history = Self.metEveryDay(30)
        let snapshot = try await snapshot(historyStart: history.last?.date, history: history)

        #expect(snapshot.streakLimit == .streakAndRecord)
    }

    @Test("A broken streak keeps its number, only the record is uncertain")
    func streakBrokenSooner() async throws {
        var history = Self.metEveryDay(30)
        history[5].minutes = 0
        let snapshot = try await snapshot(historyStart: history.last?.date, history: history)

        #expect(snapshot.streakLimit == .recordOnly)
    }

    @Test("The whole history changes nothing")
    func wholeHistory() async throws {
        let snapshot = try await snapshot(historyStart: nil, history: Self.metEveryDay(30))

        #expect(snapshot.streakLimit == .none)
    }
}
