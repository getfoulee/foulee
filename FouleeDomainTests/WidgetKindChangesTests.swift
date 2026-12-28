import Foundation
import Testing
@testable import FouleeDomain

/// The widgets reloaded for a change of the snapshot (#787, #1585).
@Suite("Widget kinds: what a change reloads")
struct WidgetKindChangesTests {
    private let today = Date(timeIntervalSince1970: 1_800_000_000)

    private var stored: WidgetSnapshot {
        WidgetSnapshot(
            steps: 4_200, stepsGoal: 6_000, minutes: 14, minutesGoal: 20,
            distanceKm: 3.1, calories: 180, streak: 12,
            waterML: 500, hydrationEnabled: true, day: today,
            floorSteps: 0, floorMinutes: 0, floorDistanceKm: 0,
            weatherText: "8° · Pluie", writtenAt: today.addingTimeInterval(3_600)
        )
    }

    private func kinds(_ change: (inout WidgetSnapshot) -> Void) -> [String] {
        var snapshot = stored
        change(&snapshot)
        return WidgetKind.drawing(changesFrom: stored, to: snapshot, today: today)
    }

    @Test("The same figures reload nothing, whatever their dates")
    func unchanged() {
        #expect(kinds { _ in }.isEmpty)
        #expect(kinds { $0.writtenAt = today.addingTimeInterval(7_200) }.isEmpty)
        #expect(kinds { $0.weatherAt = today.addingTimeInterval(7_200) }.isEmpty)
    }

    @Test("A counter, a goal or a floor reloads the counters' widgets")
    func counters() {
        #expect(kinds { $0.steps += 100 } == WidgetKind.counters)
        #expect(kinds { $0.minutesGoal = 30 } == WidgetKind.counters)
        #expect(kinds { $0.calories += 1 } == WidgetKind.counters)
        #expect(kinds { $0.floorSteps = 4_000 } == WidgetKind.counters)
    }

    @Test("The goal met reloads the streak too, which stops being in danger (#758)")
    func goalMet() {
        #expect(kinds { $0.minutes = 20 } == WidgetKind.activity)
        #expect(kinds { $0.minutesGoal = 14 } == WidgetKind.activity)
    }

    @Test("The water reloads its widget alone")
    func water() {
        #expect(kinds { $0.waterML += 250 } == [WidgetKind.hydration])
        #expect(kinds { $0.waterGoalML = 2_500 } == [WidgetKind.hydration])
    }

    @Test("The streak reloads its widget and « Ta journée »")
    func streak() {
        #expect(kinds { $0.streak += 1 } == [WidgetKind.day, WidgetKind.streak])
        #expect(kinds { $0.streakIsAtLeast = true } == [WidgetKind.day, WidgetKind.streak])
    }

    @Test("The same streak counted again reloads its widget only when it was not vouched for (#1723)")
    func streakCountedAgain() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: today)
        func kinds(countedDaysAgo days: Int) -> [String] {
            var before = stored
            (before.day, before.streakDay) = (today, calendar.startOfDay(-days, daysFrom: today))
            var after = before
            after.streakDay = today
            return WidgetKind.drawing(changesFrom: before, to: after, today: today)
        }
        // The widget drew its dash: the figure is known again.
        #expect(kinds(countedDaysAgo: 2) == [WidgetKind.day, WidgetKind.streak])
        // It already drew the figure.
        #expect(kinds(countedDaysAgo: 1).isEmpty)
        #expect(kinds(countedDaysAgo: 0).isEmpty)
    }

    @Test("Several families reload each widget once")
    func several() {
        let reloaded = kinds {
            $0.minutes += 10
            $0.streak += 1
            $0.waterML += 250
        }
        #expect(reloaded == WidgetKind.all)
        #expect(Set(reloaded).count == reloaded.count)
    }

    @Test("What is not a figure of a family reloads them all")
    func rest() {
        #expect(kinds { $0.activityMode = .running } == WidgetKind.all)
        #expect(kinds { $0.hydrationEnabled = false } == WidgetKind.all)
        #expect(kinds { $0.weatherText = "12° · Ensoleillé" } == WidgetKind.all)
        #expect(kinds { $0.walkWindowMinutes = 750 } == WidgetKind.all)
        #expect(kinds { $0.startActivity = .running } == WidgetKind.all)
    }

    @Test("A first snapshot and a new day reload them all")
    func firstAndNewDay() {
        #expect(WidgetKind.drawing(changesFrom: nil, to: stored, today: today) == WidgetKind.all)
        let tomorrow = today.addingTimeInterval(86_400)
        #expect(WidgetKind.drawing(changesFrom: stored, to: stored, today: tomorrow) == WidgetKind.all)
    }

    @Test("Every widget is in the list")
    func all() {
        #expect(Set(WidgetKind.all) == [
            WidgetKind.today, WidgetKind.stat, WidgetKind.day, WidgetKind.streak, WidgetKind.hydration
        ])
    }
}
