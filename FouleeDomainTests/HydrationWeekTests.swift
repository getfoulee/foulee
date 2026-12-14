import Foundation
import Testing
@testable import FouleeDomain

/// The Hydratation screen's week and quick amounts (issue #355).
@Suite("Hydration week")
struct HydrationWeekTests {
    /// ISO, Monday first, pinned to GMT.
    private var calendar: Calendar {
        var calendar = Calendar.iso8601Monday
        calendar.timeZone = .gmt
        return calendar
    }

    private var saturday: Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 15))!
    }

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: saturday))!
    }

    // MARK: - Week

    @Test("The week so far, Monday first and zero-filled, with Sunday still to come")
    func weekIsZeroFilled() {
        let history = HydrationHistory.make(
            series: [MetricPoint(date: day(0), value: 1_250), MetricPoint(date: day(2), value: 2_000)],
            goalML: 2_000,
            now: saturday,
            calendar: calendar
        )
        // Saturday 10 October: Monday 5 → Saturday 10, and Sunday 11 to come.
        #expect(history.days.map(\.date) == (0..<6).reversed().map { day($0) })
        #expect(history.days.map(\.milliliters) == [0, 0, 0, 2_000, 0, 1_250])
        #expect(history.daysToCome == [calendar.date(byAdding: .day, value: 1, to: day(0))!])
    }

    @Test("The goal held and the mean")
    func goalDaysAndAverage() {
        let history = HydrationHistory(
            days: [2_000, 2_500, 1_000, 0, 1_999, 2_000, 500].enumerated().map {
                HydrationHistory.Day(date: day(6 - $0.offset), milliliters: $0.element)
            },
            goalML: 2_000
        )
        #expect(history.goalDaysMet == 3)
        #expect(history.averageML == 1_428)
    }

    // MARK: - Quick amounts

    @Test("Small, set, large, bottle — around a 250 mL glass")
    func presetsAroundTheGlass() {
        let presets = HydrationServing.presets(glassML: 250)
        #expect(presets.map(\.label) == ["Petit verre", "Verre", "Grand verre", "Bouteille"])
        #expect(presets.map(\.milliliters) == [150, 250, 400, 500])
    }

    @Test("A large glass past the bottle makes the bottle bigger")
    func bottleStaysTheLargest() {
        let amounts = HydrationServing.presets(glassML: 400).map(\.milliliters)
        #expect(amounts == [240, 400, 640, 960])
        #expect(amounts == amounts.sorted())
    }
}
