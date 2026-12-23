import FouleeDomain
import Foundation
import Testing

/// When the wrist tells the iPhone about the outing (#278, #1480).
@Suite("Mirror send schedule")
struct MirrorSendScheduleTests {
    private let base = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("The first snapshot is due at once, the next one an interval later")
    func interval() {
        var schedule = MirrorSendSchedule()
        #expect(schedule.isDue(at: base))
        schedule.sending(at: base)
        #expect(!schedule.isDue(at: base.addingTimeInterval(MirrorSendSchedule.interval - 1)))
        #expect(schedule.isDue(at: base.addingTimeInterval(MirrorSendSchedule.interval)))
    }

    @Test("An unheard send spaces the next ones until one is heard")
    func unheard() {
        var schedule = MirrorSendSchedule()
        schedule.sending(at: base)
        schedule.heard(false)
        #expect(!schedule.isDue(at: base.addingTimeInterval(MirrorSendSchedule.interval)))
        #expect(schedule.isDue(at: base.addingTimeInterval(MirrorSendSchedule.unheardInterval)))
        schedule.heard(true)
        #expect(schedule.isDue(at: base.addingTimeInterval(MirrorSendSchedule.interval)))
    }

    @Test("Nothing is due while iOS refuses the mirror")
    func refused() {
        var schedule = MirrorSendSchedule()
        schedule.isRefused = true
        #expect(!schedule.isDue(at: base))
    }
}
