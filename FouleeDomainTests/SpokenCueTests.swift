import Foundation
import Testing
@testable import FouleeDomain

/// What a session says aloud besides the kilometres (#1143).
@Suite("Spoken cues")
struct SpokenCueTests {
    private let french = Locale(identifier: "fr_FR")
    private let american = Locale(identifier: "en_US")

    @Test("A timed step says its duration in words")
    func timedStep() {
        let step = IntervalStep(kind: .work, goal: .time(90), repetition: 3)

        #expect(plain(step.announcement(locale: french)) == "Effort, 1 minute et 30 secondes")
        #expect(plain(step.announcement(locale: american)) == "Work, 1 minute, 30 seconds")
    }

    @Test("A distance step says its distance")
    func distanceStep() {
        let step = IntervalStep(kind: .recovery, goal: .distance(meters: 400), repetition: 1)

        #expect(plain(step.announcement(locale: french)) == "Récup, 400 m")
    }

    @Test("An open step says only its name")
    func openStep() {
        let step = IntervalStep(kind: .coolDown, goal: .open, repetition: nil)

        #expect(step.announcement(locale: french) == "Retour au calme")
        #expect(step.announcement(locale: american) == "Cool-down")
    }

    @Test("Pause and resume are said in the app's language")
    func pauseAndResume() {
        #expect(SpokenCue.paused(locale: french) == "Séance en pause")
        #expect(SpokenCue.resumed(locale: american) == "Resuming")
    }

    @Test("A low battery says when the outing will stop, « séance » indoors")
    func lowBattery() {
        #expect(plain(SpokenCue.lowBattery(isOuting: true, locale: french)) == "Batterie faible : ta sortie s'arrêtera à 5 %")
        #expect(plain(SpokenCue.lowBattery(isOuting: false, locale: french)) == "Batterie faible : ta séance s'arrêtera à 5 %")
        #expect(SpokenCue.lowBattery(isOuting: true, locale: american) == "Low battery: your outing will stop at 5%")
        #expect(SpokenCue.lowBattery(isOuting: false, locale: american) == "Low battery: your session will stop at 5%")
    }
}
