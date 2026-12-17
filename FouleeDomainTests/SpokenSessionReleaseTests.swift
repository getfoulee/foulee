import FouleeDomain
import Testing

@Suite("Spoken session release")
struct SpokenSessionReleaseTests {
    @Test("A refused deactivation is tried again after a short wait")
    func firstRefusal() throws {
        var release = SpokenSessionRelease()
        let next = release.refused()
        let wait = try #require(next)
        #expect(wait == .milliseconds(200))
        #expect(release.tries == 2)
    }

    @Test("The waits grow and the tries stop after a second and a half")
    func spent() {
        var release = SpokenSessionRelease()
        var waits: [Duration] = []
        while let wait = release.refused() {
            waits.append(wait)
        }
        #expect(waits == SpokenSessionRelease.waits)
        #expect(waits == waits.sorted())
        #expect(waits.reduce(.zero, +) == .milliseconds(1_500))
        #expect(release.tries == 5)
    }

    @Test("Once spent, every further refusal gives up")
    func staysSpent() {
        var release = SpokenSessionRelease()
        while release.refused() != nil {}
        #expect(release.refused() == nil)
        #expect(release.tries == 5)
    }
}
