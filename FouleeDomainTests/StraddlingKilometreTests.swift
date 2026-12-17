import FouleeDomain
import Foundation
import Testing

/// A kilometre's share of each sport (#1179).
@Suite("Straddling kilometre")
struct StraddlingKilometreTests {

    /// One cumulative reading of the outing.
    private struct Reading {
        var meters: Double
        var seconds: TimeInterval
        var activity: SessionActivity

        init(_ meters: Double, _ seconds: TimeInterval, _ activity: SessionActivity) {
            (self.meters, self.seconds, self.activity) = (meters, seconds, activity)
        }
    }

    private func splits(_ readings: [Reading]) -> [KilometreSplit] {
        var recorder = SplitRecorder()
        for reading in readings {
            recorder.record(distanceMeters: reading.meters, elapsed: reading.seconds, activity: reading.activity)
        }
        return recorder.splits
    }

    private func total(_ split: KilometreSplit) -> (meters: Double, seconds: TimeInterval) {
        (split.parts.reduce(0) { $0 + $1.meters }, split.parts.reduce(0) { $0 + $1.duration })
    }

    @Test("A kilometre of one sport has one part, and its announcement is unchanged")
    func oneSport() throws {
        let split = try #require(splits([.init(0, 0, .running), .init(500, 165, .running), .init(1_100, 363, .running)]).first)
        #expect(split.parts.map(\.activity) == [.running])
        #expect(abs(total(split).meters - 1_000) < 0.001)
        #expect(abs(total(split).seconds - split.duration) < 0.001)
        #expect(!split.announcement.contains(","))
    }

    @Test("A kilometre cut once has a part per sport, each with its own pace")
    func cutOnce() throws {
        // 480 m walking in 282 s, then running: 520 m in 172.6 s.
        let split = try #require(splits([.init(0, 0, .walking), .init(480, 282, .walking), .init(1_200, 521, .running)]).first)
        #expect(split.parts.map(\.activity) == [.walking, .running])
        #expect(abs(split.parts[0].meters - 480) < 0.001)
        #expect(abs(split.parts[1].meters - 520) < 0.001)
        #expect(abs(total(split).seconds - split.duration) < 0.001)
        let runPace = try #require(split.parts[1].paceSecondsPerKm)
        #expect(abs(runPace - 239 / 720 * 1_000) < 0.01)
    }

    @Test("A kilometre cut several times keeps its sports in order and adds up")
    func cutSeveralTimes() throws {
        let split = try #require(splits([
            .init(0, 0, .walking), .init(300, 180, .walking), .init(600, 280, .running),
            .init(800, 400, .walking), .init(1_050, 480, .running)
        ]).first)
        #expect(split.parts.map(\.activity) == [.walking, .running, .walking, .running])
        #expect(abs(total(split).meters - 1_000) < 0.001)
        #expect(abs(total(split).seconds - split.duration) < 0.001)
    }

    @Test("A change right on the boundary leaves the next kilometre to the new sport")
    func changeOnBoundary() throws {
        let both = splits([.init(0, 0, .walking), .init(1_000, 600, .walking), .init(2_000, 930, .running)])
        #expect(both.map { $0.parts.map(\.activity) } == [[.walking], [.running]])
    }

    @Test("A pause in the kilometre adds no time: the clock stood still")
    func pause() throws {
        // The elapsed time does not move while paused, nor the distance.
        let split = try #require(splits([
            .init(0, 0, .running), .init(400, 130, .running), .init(400, 130, .running), .init(1_000, 330, .running)
        ]).first)
        #expect(abs(split.duration - 330) < 0.001)
        #expect(abs(total(split).seconds - 330) < 0.001)
    }

    @Test("The announcement adds the sport under way, at its own pace")
    func announcement() throws {
        let split = try #require(splits([.init(0, 0, .walking), .init(480, 282, .walking), .init(1_200, 521, .running)]).first)
        #expect(split.announcement.contains("520 mètres de course à"))
    }

    /// #1357, heard outdoors: while the sport changed, one reading counted the
    /// closed leg's time twice. The clock stepped back at the next one; the
    /// running stretch had taken those ten minutes all the same.
    @Test("A reading whose clock ran ahead at a change of sport is taken back")
    func elapsedSpikeAtAChange() throws {
        let kilometres = splits([
            .init(0, 0, .walking), .init(1_000, 360, .walking), .init(1_400, 600, .walking),
            .init(1_405, 1_205, .running), .init(1_420, 610, .running), .init(2_000, 790, .running)
        ])
        let split = try #require(kilometres.last)
        try #require(split.kilometre == 2)
        #expect(abs(split.duration - 430) < 0.001)
        #expect(abs(total(split).meters - 1_000) < 0.001)
        #expect(abs(total(split).seconds - split.duration) < 0.001)
        // The duration formatter puts no-break spaces before its units.
        let spoken = split.announcement.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ")
        #expect(spoken
            == "Kilomètre 2 en 7 minutes et 10 secondes, dont 600 mètres de course à 5 minutes et 16 secondes par kilomètre")
    }

    @Test("A kilometre's parts fill it exactly, whatever the readings lost")
    func partsFillTheirKilometre() throws {
        // The distance stood still for a minute while the clock ran: the
        // kilometre has that minute, so its parts share it.
        let split = try #require(splits([
            .init(0, 0, .walking), .init(400, 240, .walking), .init(400, 300, .walking), .init(1_000, 500, .running)
        ]).first)
        #expect(abs(split.duration - 500) < 0.001)
        #expect(abs(total(split).meters - 1_000) < 0.001)
        #expect(abs(total(split).seconds - 500) < 0.001)
        let run = try #require(split.parts.last?.duration)
        #expect(run <= split.duration)
    }
}
