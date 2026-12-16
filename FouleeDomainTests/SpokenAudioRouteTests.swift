import FouleeDomain
import Foundation
import Testing

@Suite("Spoken audio route")
struct SpokenAudioRouteTests {
    private let start = Date(timeIntervalSince1970: 1_765_000_000)

    @Test("An announcement first tries the route the music plays on")
    func sharedFirst() {
        let route = SpokenAudioRoute()
        #expect(route.output(at: start) == .shared)
    }

    @Test("A refused route leaves the next announcements on the speaker")
    func refusedStaysOnSpeaker() {
        var route = SpokenAudioRoute()
        route.refused(at: start)
        #expect(route.output(at: start) == .speaker)
        #expect(route.output(at: start.addingTimeInterval(SpokenAudioRoute.retryDelay - 1)) == .speaker)
    }

    @Test("The shared route is tried again once the delay is over")
    func retriedAfterDelay() {
        var route = SpokenAudioRoute()
        route.refused(at: start)
        #expect(route.output(at: start.addingTimeInterval(SpokenAudioRoute.retryDelay)) == .shared)
    }

    @Test("An accepted route forgets the refusal")
    func acceptedForgets() {
        var route = SpokenAudioRoute()
        route.refused(at: start)
        route.accepted()
        #expect(route.output(at: start.addingTimeInterval(1)) == .shared)
    }
}
