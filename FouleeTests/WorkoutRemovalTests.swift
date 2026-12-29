import FouleeDomain
import Foundation
import HealthKit
import Testing
@testable import Foulee

/// « Supprimer la séance » takes the measures Foulée wrote with it (#1145),
/// asks for no more than those, and never costs the deletion itself.
@Suite("Workout removal")
struct WorkoutRemovalTests {
    private struct Refused: Error {}

    private static let energy = HKQuantityType(.activeEnergyBurned)
    private static let heartRate = HKQuantityType(.heartRate)

    private static func sample(_ type: HKQuantityType, _ unit: HKUnit) -> HKSample {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        return HKQuantitySample(type: type, quantity: HKQuantity(unit: unit, doubleValue: 90), start: date, end: date)
    }

    private static let samples = [sample(energy, .kilocalorie()), sample(heartRate, HKUnit(from: "count/min"))]

    /// What the removal did, in order.
    private func removal(
        of measures: [HKSample], refusing refused: Set<String> = [], into steps: LockedRef<[String]>
    ) -> WorkoutRemoval {
        let note: @Sendable (String) throws -> Void = { step in
            steps.set(steps.value + [step])
            if refused.contains(step) { throw Refused() }
        }
        return WorkoutRemoval(
            measures: { _ in measures },
            authorize: { try note("authorize \($0.count)") },
            deleteWorkouts: { try note("workouts \($0.count)") },
            deleteMeasures: { try note($0.first?.sampleType.identifier ?? "none") }
        )
    }

    @Test("A session with no measure of Foulée's is deleted without asking anything")
    func nothingToAsk() async throws {
        let steps = LockedRef<[String]>([])
        try await removal(of: [], into: steps)([UUID()])
        #expect(steps.value == ["workouts 1"])
    }

    @Test("The measures are asked for, then deleted after the workouts, both halves of a merged session at once")
    func measuresFollow() async throws {
        let steps = LockedRef<[String]>([])
        try await removal(of: Self.samples, into: steps)([UUID(), UUID()])
        #expect(steps.value.prefix(2) == ["authorize 2", "workouts 2"])
        #expect(Set(steps.value.dropFirst(2)) == [Self.energy.identifier, Self.heartRate.identifier])
    }

    @Test("A refusal, or a measure Santé keeps, does not keep the session nor the other measures")
    func refusalStillDeletes() async throws {
        let steps = LockedRef<[String]>([])
        try await removal(of: Self.samples, refusing: ["authorize 2", Self.energy.identifier], into: steps)([UUID()])
        #expect(steps.value.contains("workouts 1"))
        #expect(steps.value.contains(Self.heartRate.identifier))
    }

    @Test("Workouts Santé keeps leave their measures alone, and the failure is told")
    func keptWorkoutKeepsItsMeasures() async {
        let steps = LockedRef<[String]>([])
        let removal = removal(of: Self.samples, refusing: ["workouts 1"], into: steps)
        await #expect(throws: Refused.self) { try await removal([UUID()]) }
        #expect(steps.value == ["authorize 2", "workouts 1"])
    }

    @Test("The types asked for are the day's totals and the heart rate, never the workout's nor the water's")
    func onlyMeasures() {
        let types = Set(WorkoutRemoval.measureTypes)
        #expect(types.isSuperset(of: [Self.energy, Self.heartRate, HKQuantityType(.stepCount), HKQuantityType(.distanceCycling)]))
        #expect(!types.contains(HKQuantityType(.dietaryWater)))
    }
}
