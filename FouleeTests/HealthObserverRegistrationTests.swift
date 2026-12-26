import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The Santé observers are registered once the authorisation was asked, and
/// once only (#1585).
@Suite("Health observer registration")
struct HealthObserverRegistrationTests {
    private let asked = LockedRef<HealthWake>([])
    private let refused = LockedRef<HealthWake>([])
    /// The types Santé will not answer for.
    private let unreadable = LockedRef<HealthWake>([])
    private let log = LockedRef<[String]>([])

    private var system: HealthObserverRegistration.System {
        HealthObserverRegistration.System(
            wasAsked: { [asked, unreadable] in unreadable.value.contains($0) ? nil : asked.value.contains($0) },
            enableDelivery: { [refused, log] wake in
                log.set(log.value + ["deliver \(wake.rawValue)"])
                return !refused.value.contains(wake)
            },
            observe: { [log] wake in log.set(log.value + ["observe \(wake.rawValue)"]) }
        )
    }

    private func entries(_ verb: String) -> [String] {
        log.value.filter { $0.hasPrefix(verb) }
    }

    /// A first install: the process starts before the onboarding's Santé
    /// sheet, and `TodayStore.bootstrap` calls again after it.
    @Test("Before the authorisation nothing is registered, and the call after it registers")
    func retriedAfterTheAuthorisation() async {
        let registration = HealthObserverRegistration()
        await registration.register(with: system)
        #expect(log.value.isEmpty)

        asked.set(.observers)
        await registration.register(with: system)
        #expect(entries("observe").count == 3)
        #expect(entries("deliver").count == 3)
    }

    /// A launch behind a locked screen: Santé answers the status with an
    /// error, as it may for hours.
    @Test("When Santé will not say whether it was asked, the observers are registered all the same, once (#1719)")
    func registeredWhenTheStatusIsUnreadable() async {
        unreadable.set(.observers)
        let registration = HealthObserverRegistration()
        await registration.register(with: system)
        #expect(entries("observe").count == 3)
        #expect(entries("deliver").count == 3)

        await registration.register(with: system)
        asked.set(.observers)
        unreadable.set([])
        await registration.register(with: system)
        #expect(entries("observe").count == 3)
        #expect(entries("deliver").count == 3)
    }

    @Test("An observer started without knowing is started again after the sheet, when Santé says it was never asked")
    func restartedAfterTheAuthorisation() async {
        unreadable.set(.observers)
        let registration = HealthObserverRegistration()
        await registration.register(with: system)
        #expect(entries("observe").count == 3)

        // Readable again, and never asked: those observers died.
        unreadable.set([])
        await registration.register(with: system)
        #expect(entries("observe").count == 3)

        asked.set(.observers)
        await registration.register(with: system)
        await registration.register(with: system)
        #expect(entries("observe").count == 6)
        #expect(entries("deliver").count == 6)
    }

    @Test("An observer is started once, however often the app asks")
    func once() async {
        asked.set(.observers)
        let registration = HealthObserverRegistration()
        await registration.register(with: system)
        await registration.register(with: system)
        async let first: Void = registration.register(with: system)
        async let second: Void = registration.register(with: system)
        _ = await (first, second)
        #expect(entries("observe").count == 3)
        #expect(entries("deliver").count == 3)
    }

    @Test("A type asked for later is registered then, the others left alone")
    func typeByType() async {
        asked.set([.steps, .workouts])
        let registration = HealthObserverRegistration()
        await registration.register(with: system)
        #expect(entries("observe") == ["observe \(HealthWake.steps.rawValue)", "observe \(HealthWake.workouts.rawValue)"])

        asked.set(.observers)
        await registration.register(with: system)
        #expect(entries("observe").last == "observe \(HealthWake.water.rawValue)")
        #expect(entries("observe").count == 3)
    }

    @Test("A delivery iOS refused is asked for again, its observer not started twice")
    func refusedDelivery() async {
        asked.set(.observers)
        refused.set(.water)
        let registration = HealthObserverRegistration()
        await registration.register(with: system)
        #expect(entries("observe").count == 3)

        refused.set([])
        await registration.register(with: system)
        #expect(entries("observe").count == 3)
        #expect(entries("deliver").filter { $0 == "deliver \(HealthWake.water.rawValue)" }.count == 2)
        #expect(entries("deliver").count == 4)
    }
}
