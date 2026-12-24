import FouleeDomain
import FouleeHealth
import os
import Testing
@testable import Foulee

@Suite("Onboarding permissions")
struct OnboardingPermissionsTests {
    @Test("A new install has both sheets to show")
    func newInstallAsksBoth() async {
        let permissions = await OnboardingPermissions.current(
            health: health(needsSetup: true), motion: motion(access: .notDetermined)
        )

        #expect(permissions == OnboardingPermissions(healthAsked: false, motionAsked: false))
        #expect(permissions.hasSomethingToAsk)
    }

    @Test("After a reset, what was already answered reads as asked from the start")
    func resetReadsAsAsked() async {
        let permissions = await OnboardingPermissions.current(
            health: health(needsSetup: false), motion: motion(access: .denied)
        )

        #expect(permissions == OnboardingPermissions(healthAsked: true, motionAsked: true))
        #expect(!permissions.hasSomethingToAsk)
    }

    @Test("A Santé status that cannot be read counts as not asked")
    func unreadableStatusStillAsks() async {
        var client = HealthMetricsClient.testValue
        client.needsSetupAuthorization = { throw StatusUnavailable() }

        let permissions = await OnboardingPermissions.current(health: client, motion: motion(access: .granted))

        #expect(permissions == OnboardingPermissions(healthAsked: false, motionAsked: true))
    }

    @Test("The button asks Santé then the motion, each once")
    func asksWhatRemainsInOrder() async {
        let asked = OSAllocatedUnfairLock(initialState: [String]())

        await OnboardingPermissions().askRemaining(
            health: health(needsSetup: true, asked: asked), motion: motion(access: .notDetermined, asked: asked)
        )

        #expect(asked.withLock { $0 } == ["health", "motion"])
    }

    @Test("A sheet already shown is not raised again")
    func skipsWhatWasAsked() async {
        let asked = OSAllocatedUnfairLock(initialState: [String]())

        await OnboardingPermissions(healthAsked: true, motionAsked: false).askRemaining(
            health: health(needsSetup: false, asked: asked), motion: motion(access: .notDetermined, asked: asked)
        )
        await OnboardingPermissions(healthAsked: true, motionAsked: true).askRemaining(
            health: health(needsSetup: false, asked: asked), motion: motion(access: .granted, asked: asked)
        )

        #expect(asked.withLock { $0 } == ["motion"])
    }

    @Test("A Santé sheet that fails does not keep the motion from being asked")
    func healthFailureStillAsksMotion() async {
        let asked = OSAllocatedUnfairLock(initialState: [String]())
        var client = HealthMetricsClient.testValue
        client.requestSetupAuthorization = { throw StatusUnavailable() }

        await OnboardingPermissions().askRemaining(
            health: client, motion: motion(access: .notDetermined, asked: asked)
        )

        #expect(asked.withLock { $0 } == ["motion"])
    }

    private struct StatusUnavailable: Error {}

    private func health(
        needsSetup: Bool,
        asked: OSAllocatedUnfairLock<[String]>? = nil
    ) -> HealthMetricsClient {
        var client = HealthMetricsClient.testValue
        client.needsSetupAuthorization = { needsSetup }
        client.requestSetupAuthorization = {
            asked?.withLock { $0.append("health") }
            return true
        }
        return client
    }

    private func motion(
        access: Access,
        asked: OSAllocatedUnfairLock<[String]>? = nil
    ) -> MotionActivityClient {
        MotionActivityClient(
            isAvailable: { true },
            openStream: { _ in },
            closeStream: {},
            access: { access },
            requestAccess: {
                asked?.withLock { $0.append("motion") }
                return access
            }
        )
    }
}
