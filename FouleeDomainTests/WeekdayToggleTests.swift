import FouleeDomain
import Testing

@Suite("Ticking the active days")
struct WeekdayToggleTests {
    @Test("A day not ticked is added, a ticked one removed")
    func togglesBothWays() {
        let days: Set<Weekday> = [.monday, .friday]
        #expect(days.toggling(.tuesday) == [.monday, .tuesday, .friday])
        #expect(days.toggling(.friday) == [.monday])
    }

    @Test("Without the guard, the last day can go: the onboarding then holds Continuer back")
    func lastDayCanGoWithoutTheGuard() {
        let days: Set<Weekday> = [.sunday]
        #expect(days.toggling(.sunday).isEmpty)
    }

    @Test("With the guard, the last day stays and the others still move")
    func lastDayStaysWithTheGuard() {
        let last: Set<Weekday> = [.sunday]
        #expect(last.toggling(.sunday, keepingOne: true) == [.sunday])
        #expect(last.toggling(.monday, keepingOne: true) == [.monday, .sunday])
        let two: Set<Weekday> = [.monday, .sunday]
        #expect(two.toggling(.sunday, keepingOne: true) == [.monday])
    }
}
