import FouleeDomain
import Foundation
import Testing

@Suite("Sport change cue")
struct SportChangeCueTests {
    @Test("Into a run it rises, into a walk it falls")
    func direction() {
        #expect(SessionActivity.running.changeDirection(from: .walking) == .up)
        #expect(SessionActivity.walking.changeDirection(from: .running) == .down)
    }

    @Test("No change, or another pair of sports, plays nothing")
    func none() {
        #expect(SessionActivity.running.changeDirection(from: .running) == nil)
        #expect(SessionActivity.cycling.changeDirection(from: .walking) == nil)
    }

    @Test("A haptic within 1.5 s of the last one waits for the rest of the gap")
    func spacing() {
        let now = Date(timeIntervalSince1970: 1_754_000_000)
        #expect(HapticSpacing.wait(lastPlayed: nil, now: now) == 0)
        #expect(HapticSpacing.wait(lastPlayed: now.addingTimeInterval(-0.5), now: now) == 1)
        #expect(HapticSpacing.wait(lastPlayed: now.addingTimeInterval(-3), now: now) == 0)
    }

    @Test("A change that held is said by its sport's name")
    func announced() throws {
        let text = try #require(SportChangeAnnouncement.text(current: .running, lastSaid: .walking))
        #expect(text == SessionActivity.running.label)
        #expect(SportChangeAnnouncement.text(current: .hiking, lastSaid: .walking) == SessionActivity.hiking.label)
    }

    @Test("A change undone before it settled says nothing")
    func undone() {
        #expect(SportChangeAnnouncement.text(current: .walking, lastSaid: .walking) == nil)
    }
}
