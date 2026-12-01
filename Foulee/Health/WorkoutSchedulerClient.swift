import Dependencies
import FouleeDomain
import FouleeHealth
import Foundation
import HealthKit
import WorkoutKit

/// A challenge WorkoutKit holds for the watch (#756).
nonisolated struct ScheduledChallenge: Identifiable, Equatable, Sendable {
    var plan: WorkoutPlan
    /// The minute it was scheduled at, as WorkoutKit keeps it.
    var components: DateComponents
    var date: Date

    var id: UUID { plan.id }

    /// « Vélo · 20 min », the name it was scheduled with.
    var title: String {
        guard case .custom(let workout) = plan.workout else { return "" }
        return workout.displayName ?? ""
    }

    /// The figure of its sport, a neutral one for a sport Foulée cannot name.
    var glyph: String {
        SportID(plan.workout.activity)?.descriptor.glyph ?? ActivityGlyph.mixedCardio
    }
}

/// WorkoutKit's scheduler, as closures, so the Bilan's challenges are tested
/// without a paired watch (#756).
nonisolated struct WorkoutSchedulerClient: Sendable {
    /// Whether this iPhone can schedule at all: a paired watch is needed.
    var isSupported: @Sendable () -> Bool
    /// Asks the first time; whether scheduling is allowed.
    var requestAuthorization: @Sendable () async -> Bool
    var schedule: @Sendable (_ plan: WorkoutPlan, _ at: DateComponents) async -> Void
    /// The challenges this app scheduled, in no particular order.
    var scheduled: @Sendable () async -> [ScheduledChallenge]
    var remove: @Sendable (ScheduledChallenge) async -> Void
}

nonisolated extension WorkoutSchedulerClient: DependencyKey {
    static let liveValue = WorkoutSchedulerClient(
        isSupported: { WorkoutScheduler.isSupported },
        requestAuthorization: { await WorkoutScheduler.shared.requestAuthorization() == .authorized },
        schedule: { await WorkoutScheduler.shared.schedule($0, at: $1) },
        scheduled: {
            await WorkoutScheduler.shared.scheduledWorkouts.compactMap { scheduled in
                Calendar.current.date(from: scheduled.date).map {
                    ScheduledChallenge(plan: scheduled.plan, components: scheduled.date, date: $0)
                }
            }
        },
        remove: { await WorkoutScheduler.shared.remove($0.plan, at: $0.components) }
    )

    static let testValue = WorkoutSchedulerClient(
        isSupported: { false },
        requestAuthorization: { false },
        schedule: { _, _ in },
        scheduled: { [] },
        remove: { _ in }
    )
}

nonisolated extension DependencyValues {
    var workoutScheduler: WorkoutSchedulerClient {
        get { self[WorkoutSchedulerClient.self] }
        set { self[WorkoutSchedulerClient.self] = newValue }
    }
}

nonisolated extension StreakChallenge {
    /// What WorkoutKit schedules: one timed step of the sport, named by the
    /// challenge, where the sport happens.
    var plan: WorkoutPlan {
        let step = IntervalStep(.work, goal: .time(Double(minutes), .minutes))
        let workout = CustomWorkout(
            activity: sport.hkActivityType,
            location: sport.descriptor.location == .indoor ? .indoor : .outdoor,
            displayName: title,
            blocks: [IntervalBlock(steps: [step])]
        )
        return WorkoutPlan(.custom(workout))
    }

    /// Whether the watch's Exercice app takes this sport.
    var isSupportedByWorkoutKit: Bool {
        CustomWorkout.supportsActivity(sport.hkActivityType)
    }
}
