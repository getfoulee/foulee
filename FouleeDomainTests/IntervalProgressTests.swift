import FouleeDomain
import Foundation
import Testing

/// Custom intervals, as Garmin's « Intervalles » button builds them (#879).
@Suite("Interval plans")
struct IntervalProgressTests {
    private let track = IntervalPlan(
        warmUp: .time(600),
        work: .distance(meters: 400),
        recovery: .time(90),
        repeats: 3,
        coolDown: .open
    )

    @Test("Steps follow the plan, with no recovery after the last effort")
    func steps() {
        let kinds = track.steps.map(\.kind)
        #expect(kinds == [.warmUp, .work, .recovery, .work, .recovery, .work, .coolDown])
        #expect(track.steps.map(\.repetition) == [nil, 1, 1, 2, 2, 3, nil])
    }

    @Test("A plan without recovery chains its efforts")
    func noRecovery() {
        let circuit = IntervalPlan(work: .time(40), recovery: nil, repeats: 2)
        #expect(circuit.steps.map(\.kind) == [.work, .work])
    }

    @Test("Repeats stay within 1 and 99")
    func repeats() {
        #expect(IntervalPlan(work: .open, recovery: nil, repeats: 0).repeats == 1)
        #expect(IntervalPlan(work: .open, recovery: nil, repeats: 500).repeats == 99)
    }

    @Test("A distance goal is only allowed to a sport that measures one")
    func allowed() {
        #expect(track.isAllowed(for: SportID.running.descriptor))
        #expect(!track.isAllowed(for: SportID.strength.descriptor))
        let circuit = IntervalPlan(work: .time(40), recovery: .time(20), repeats: 8)
        #expect(circuit.isAllowed(for: SportID.strength.descriptor))
    }

    @Test("A time step counts down the active time and ends at its goal")
    func timeStep() throws {
        var progress = IntervalProgress(plan: track)
        #expect(progress.remaining(elapsed: 250, distance: 700) == .time(350))

        let began = progress.advance(elapsed: 605, distance: 1_500)
        #expect(began.map(\.kind) == [.work])
        // The effort started at 600 s, where the warm-up ended.
        #expect(progress.stepStartElapsed == 600)
        #expect(progress.remaining(elapsed: 605, distance: 1_500) == .distance(meters: 400))
    }

    @Test("A distance step ends where its distance was reached")
    func distanceStep() {
        var progress = IntervalProgress(plan: track)
        progress.advance(elapsed: 600, distance: 1_500)
        #expect(progress.advance(elapsed: 680, distance: 1_850).isEmpty)

        let began = progress.advance(elapsed: 690, distance: 1_910)
        #expect(began.map(\.kind) == [.recovery])
        #expect(progress.stepStartDistance == 1_900)
        #expect(progress.currentStep?.repetition == 1)
    }

    @Test("A long gap skips every step it overshot")
    func overshoot() {
        let circuit = IntervalPlan(work: .time(40), recovery: .time(20), repeats: 2)
        var progress = IntervalProgress(plan: circuit)
        let began = progress.advance(elapsed: 70, distance: 0)
        #expect(began.map(\.kind) == [.recovery, .work])
        #expect(progress.remaining(elapsed: 70, distance: 0) == .time(30))
    }

    @Test("An open step waits for « Suivant »")
    func openStep() {
        let plan = IntervalPlan(work: .open, recovery: .time(60), repeats: 2)
        var progress = IntervalProgress(plan: plan)
        #expect(progress.advance(elapsed: 10_000, distance: 0).isEmpty)
        #expect(progress.remaining(elapsed: 10_000, distance: 0) == .open)

        let next = progress.skip(elapsed: 300, distance: 0)
        #expect(next?.kind == .recovery)
        #expect(progress.remaining(elapsed: 330, distance: 0) == .time(30))
    }

    @Test("The plan ends, and the session carries on as a free one")
    func finishes() {
        let plan = IntervalPlan(work: .time(30), recovery: nil, repeats: 1)
        var progress = IntervalProgress(plan: plan)
        #expect(progress.advance(elapsed: 30, distance: 0).isEmpty)
        #expect(progress.isFinished)
        #expect(progress.remaining(elapsed: 40, distance: 0) == nil)
        #expect(progress.skip(elapsed: 40, distance: 0) == nil)
    }

    @Test("A plan resumes at its step after a relaunch")
    func roundTrip() throws {
        var progress = IntervalProgress(plan: track)
        progress.advance(elapsed: 600, distance: 1_500)
        let data = try JSONEncoder().encode(progress)
        let decoded = try JSONDecoder().decode(IntervalProgress.self, from: data)
        #expect(decoded == progress)
        #expect(decoded.plan.version == IntervalPlan.currentVersion)
    }

    @Test("Intervals are offered to the sports that move on their own effort")
    func offered() {
        #expect(IntervalPlan.isOffered(to: SportID.running.descriptor))
        #expect(IntervalPlan.isOffered(to: SportID.strength.descriptor))
        #expect(IntervalPlan.isOffered(to: SportID.cycling.descriptor))
        #expect(!IntervalPlan.isOffered(to: SportID.poolSwimming.descriptor))
        #expect(!IntervalPlan.isOffered(to: SportID.triathlon.descriptor))
        #expect(!IntervalPlan.isOffered(to: SportID.downhillSkiing.descriptor))
    }

    @Test("Goals read « 1 min 30 », « 400 m », « 1,5 km »")
    func labels() {
        let french = Locale(identifier: "fr_FR")
        #expect(IntervalPlan.Goal.time(90).label(locale: french) == "1\u{00A0}min 30")
        #expect(IntervalPlan.Goal.time(45).label(locale: french) == "45\u{00A0}s")
        #expect(IntervalPlan.Goal.time(1_200).label(locale: french) == "20\u{00A0}min")
        #expect(IntervalPlan.Goal.distance(meters: 400).label(locale: french) == "400\u{00A0}m")
        #expect(IntervalPlan.Goal.distance(meters: 1_500).label(locale: french) == "1,5 km")
        #expect(IntervalPlan.Goal.distance(meters: 2_000).label(locale: french) == "2 km")
    }

    @Test("Efforts done are counted up to a step")
    func effortsDone() {
        #expect(track.effortsDone(before: 0) == 0)
        #expect(track.effortsDone(before: 3) == 1)
        #expect(track.effortsDone(before: track.steps.count) == 3)
    }

    @Test("The last plan of a sport is kept, and one it cannot run is not offered")
    func preference() {
        final class Store: SettingsKeyValueStore {
            var values: [String: Any] = [:]
            func object(forKey key: String) -> Any? { values[key] }
            func set(_ value: Any?, forKey key: String) { values[key] = value }
            func removeObject(forKey key: String) { values[key] = nil }
        }
        let store = Store()
        #expect(IntervalPlanPreference.read(for: .running, from: store) == .standard)
        IntervalPlanPreference.write(track, for: .running, to: store)
        #expect(IntervalPlanPreference.read(for: .running, from: store) == track)
        IntervalPlanPreference.write(track, for: .strength, to: store)
        #expect(IntervalPlanPreference.read(for: .strength, from: store) == .standard)

        // Offered again: only the sports that have a plan of their own, in
        // the order asked, never a sport that cannot run its plan.
        #expect(IntervalPlanPreference.saved(among: [.walking, .strength, .running], from: store)
            == [SavedIntervals(activity: .running, plan: track)])
        for sport in [SportID.walking, .cycling, .hiking] {
            IntervalPlanPreference.write(.standard, for: sport, to: store)
        }
        let offered = IntervalPlanPreference.saved(among: [.cycling, .walking, .hiking, .running], from: store)
        #expect(offered.map(\.activity) == [.cycling, .walking, .hiking])
        #expect(offered.first?.plan.summary(locale: Locale(identifier: "fr_FR")) == "8\u{00A0}×\u{00A0}1\u{00A0}min")

        // A plan a newer build wrote is not offered: the standard one is.
        var newer = track
        newer.version = IntervalPlan.currentVersion + 1
        IntervalPlanPreference.write(newer, for: .running, to: store)
        #expect(IntervalPlanPreference.read(for: .running, from: store) == .standard)
        #expect(!IntervalPlanPreference.saved(among: [.running], from: store).contains { $0.activity == .running })
    }
}
