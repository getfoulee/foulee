import Foundation
import Testing
@testable import FouleeDomain

/// An error message names what to do (issue #1301).
@Suite("Failure notice")
struct FailureNoticeTests {
    private func healthKitError(_ code: Int) -> NSError {
        NSError(domain: FailureNotice.Cause.healthKitDomain, code: code, userInfo: [NSLocalizedDescriptionKey: "HealthKit dit non"])
    }

    @Test("The cause is read from HealthKit's code, the deadline, or nothing")
    func causes() {
        #expect(FailureNotice.Cause(healthKitError(4)) == .denied)
        #expect(FailureNotice.Cause(healthKitError(5)) == .denied)
        #expect(FailureNotice.Cause(healthKitError(6)) == .locked)
        #expect(FailureNotice.Cause(healthKitError(1)) == .unavailable)
        #expect(FailureNotice.Cause(healthKitError(2)) == .unavailable)
        #expect(FailureNotice.Cause(healthKitError(3)) == .other)
        #expect(FailureNotice.Cause(Deadline.Expired()) == .timedOut)
        #expect(FailureNotice.Cause(NSError(domain: NSCocoaErrorDomain, code: 4)) == .other)
    }

    @Test("The system's sentence is kept as the detail, under a message of its own")
    func detail() {
        let notice = FailureNotice(.save, error: healthKitError(4))
        #expect(notice.cause == .denied)
        #expect(notice.detail == "HealthKit dit non")
        #expect(notice.shownDetail == "HealthKit dit non")
        #expect(!notice.message.contains("HealthKit dit non"))
        #expect(FailureNotice(.save, cause: .other).shownDetail == nil)
    }

    @Test("Every step and cause has a message that names an action")
    func everyMessage() {
        for step in FailureNotice.Step.allCases {
            for cause in FailureNotice.Cause.allCases {
                let notice = FailureNotice(step, cause: cause)
                #expect(notice.message.hasPrefix(notice.problem))
                #expect(notice.message.hasSuffix(notice.remedyText))
                #expect(!notice.remedyText.isEmpty)
            }
        }
    }

    @Test("A refusal sends to Santé, whatever was being done")
    func refusal() {
        #expect(FailureNotice(.refresh, cause: .denied).remedyText == "Vérifie que Foulée peut lire tes données dans Santé.")
        #expect(FailureNotice(.start, cause: .denied).remedyText == "Vérifie que Foulée peut écrire dans Santé, puis réessaie.")
        for step in FailureNotice.Step.allCases {
            #expect(FailureNotice(step, cause: .denied).remedy == .openHealth)
        }
    }

    @Test("A page that refreshes says to pull, one that does not says to reopen")
    func reading() {
        #expect(FailureNotice(.refresh, cause: .timedOut).message == "Santé ne répond pas. Tire vers le bas pour réessayer.")
        #expect(FailureNotice(.read, cause: .other).remedyText == "Ferme et rouvre cette page pour réessayer.")
        #expect(FailureNotice(.refresh, cause: .other).remedy == nil)
    }

    @Test("A save that failed sends to Santé's permissions, with its button")
    func save() {
        let outing = FailureNotice(.save, cause: .other, isOuting: true)
        #expect(outing.message == "Sortie non enregistrée dans Santé. Vérifie que Foulée peut écrire dans Santé.")
        #expect(FailureNotice(.save, cause: .timedOut).problem == "Séance non enregistrée dans Santé.")
        #expect(outing.remedy == .openHealth)
    }

    @Test("A glass Santé refused says so and opens Santé (#1449)")
    func water() {
        let notice = FailureNotice(.logWater, cause: .other)
        #expect(notice.message == "Verre non enregistré dans Santé. Vérifie que Foulée peut écrire dans Santé.")
        #expect(notice.remedy == .openHealth)
    }

    @Test("A deletion Santé refused can be retried, or done in Santé")
    func delete() {
        let notice = FailureNotice(.delete, cause: .other)
        #expect(notice.message == "Santé n'a pas supprimé la séance. Réessaie, ou supprime-la depuis Santé.")
        #expect(notice.remedy == .openHealth)
    }

    @Test("A locked device is unlocked, a missing Santé restarted")
    func device() {
        #expect(FailureNotice(.start, cause: .locked).remedyText == "Déverrouille ton iPhone, puis réessaie.")
        #expect(FailureNotice(.read, cause: .unavailable).remedyText == "Redémarre ton iPhone, puis réessaie.")
        #expect(FailureNotice(.start, cause: .unavailable).remedy == nil)
    }
}
