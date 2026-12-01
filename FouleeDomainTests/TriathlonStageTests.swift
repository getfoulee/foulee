import FouleeDomain
import Testing

/// The order of a triathlon and what each stage records (#754).
@Suite("Triathlon stage")
struct TriathlonStageTests {
    @Test("Swim, transition, bike, transition, run, then nothing")
    func order() {
        var stages: [TriathlonStage] = [.swim]
        while let next = stages.last?.next { stages.append(next) }
        #expect(stages == [.swim, .firstTransition, .bike, .secondTransition, .run])
    }

    @Test("The disciplines are an open-water swim, a ride and a run; transitions have none")
    func activities() {
        #expect(TriathlonStage.swim.activity == .openWaterSwimming)
        #expect(TriathlonStage.bike.activity == .cycling)
        #expect(TriathlonStage.run.activity == .running)
        #expect(TriathlonStage.firstTransition.isTransition)
        #expect(TriathlonStage.secondTransition.isTransition)
        #expect(TriathlonStage.bike.isTransition == false)
    }

    @Test("A relaunched triathlon finds its stage from the activities begun")
    func recovery() {
        #expect(TriathlonStage(activitiesBegun: 0) == nil)
        #expect(TriathlonStage(activitiesBegun: 1) == .swim)
        #expect(TriathlonStage(activitiesBegun: 3) == .bike)
        #expect(TriathlonStage(activitiesBegun: 5) == .run)
        #expect(TriathlonStage(activitiesBegun: 6) == nil)
    }

    @Test("A triathlon is one swimBikeRun workout, on the watch alone")
    func descriptor() {
        let descriptor = SportID.triathlon.descriptor
        #expect(descriptor.healthKitActivityRawValue == 82)
        #expect(descriptor.devices == .watchOnly)
        #expect(descriptor.pausesAtStops == false, "only its ride pauses at stops")
    }
}
