import FouleeDomain
import FouleeHealth
import HealthKit
import Testing

/// The sport the watch reads from the configuration the iPhone starts it
/// with (#283, #1685).
@Suite("Session activity from a workout configuration")
struct SessionActivityConfigurationTests {
    @Test("Every sport comes back as itself, a trail apart", arguments: SessionActivity.allCases)
    func roundTrip(activity: SessionActivity) {
        let read = SessionActivity(WorkoutEngine.configuration(for: activity))
        // HealthKit has no trail: it is an outdoor run.
        #expect(read == (activity == .trailRunning ? .running : activity))
    }

    @Test("Open water is not taken for the pool, nor the treadmill for the road")
    func sharedTypes() {
        #expect(SessionActivity(WorkoutEngine.configuration(for: .openWaterSwimming)) == .openWaterSwimming)
        #expect(SessionActivity(WorkoutEngine.configuration(for: .poolSwimming)) == .poolSwimming)
        #expect(SessionActivity(WorkoutEngine.configuration(for: .indoorRunning)) == .indoorRunning)
        #expect(SessionActivity(WorkoutEngine.configuration(for: .indoorCycling)) == .indoorCycling)
    }

    @Test("A sport Foulée does not record is refused")
    func unknownSport() {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .golf
        #expect(SessionActivity(configuration) == nil)
    }

    @Test("A configuration that does not say where still names a sport of its type")
    func unknownLocation() {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .running
        #expect(SessionActivity(configuration) == .running)
    }
}
