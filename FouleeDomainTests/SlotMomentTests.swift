import Testing
@testable import FouleeDomain

/// The home's countdown against the time slot (#1586).
@Suite("Slot moment")
struct SlotMomentTests {
    private static let slot = TimeOfDay(hour: 12, minute: 0)...TimeOfDay(hour: 13, minute: 30)

    @Test("Before the slot, the minutes left until its start")
    func ahead() {
        #expect(SlotMoment(slot: Self.slot, now: TimeOfDay(hour: 9, minute: 15)) == .ahead(minutes: 165))
        #expect(SlotMoment(slot: Self.slot, now: TimeOfDay(hour: 11, minute: 59)) == .ahead(minutes: 1))
    }

    @Test("From its start to its end, the slot is open")
    func open() {
        #expect(SlotMoment(slot: Self.slot, now: TimeOfDay(hour: 12, minute: 0)) == .open)
        #expect(SlotMoment(slot: Self.slot, now: TimeOfDay(hour: 13, minute: 30)) == .open)
    }

    @Test("After its end, the slot has passed")
    func passed() {
        #expect(SlotMoment(slot: Self.slot, now: TimeOfDay(hour: 13, minute: 31)) == .passed)
        #expect(SlotMoment(slot: Self.slot, now: TimeOfDay(hour: 20, minute: 0)) == .passed)
    }
}
