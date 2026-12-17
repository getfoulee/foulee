import Dependencies
import FouleeDomain
import Testing
@testable import Foulee

/// The position's notice (#1314): shown before iOS asks, at the first outing
/// that draws a route, and nowhere else.
@Suite("Position notice before the first outing")
struct LocationNoticeTests {
    private func needsNotice(_ activity: SessionActivity, access: Access) async -> Bool {
        await withDependencies {
            $0.location.access = { access }
        } operation: {
            await ActiveSessionStore().needsLocationNotice(for: activity)
        }
    }

    @Test("Never asked, an outing that draws a route announces the position")
    func announcedWhenNeverAsked() async {
        #expect(await needsNotice(.walking, access: .notDetermined))
    }

    @Test("Answered once, granted or refused, the notice never comes back")
    func silentOnceAnswered() async {
        #expect(await needsNotice(.walking, access: .granted) == false)
        #expect(await needsNotice(.walking, access: .denied) == false)
    }

    @Test("A session without a route asks for no position, so says nothing")
    func silentWithoutARoute() async {
        #expect(await needsNotice(.strength, access: .notDetermined) == false)
    }
}
