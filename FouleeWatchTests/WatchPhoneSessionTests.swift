import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// The phone's session on the wrist (issue #342): what is shown, and the
/// commands sent back.
@Suite("Watch phone session")
struct WatchPhoneSessionTests {
    private let now = Date(timeIntervalSince1970: 1_754_000_000)
    private struct Unreachable: Error {}

    private func snapshot(
        _ phase: SessionSnapshot.Phase = .active,
        sentAgo: TimeInterval = 0,
        route: [MirroredRoutePortion] = []
    ) -> SessionSnapshot {
        SessionSnapshot(
            sentAt: now.addingTimeInterval(-sentAgo),
            outingStartedAt: now.addingTimeInterval(-sentAgo).addingTimeInterval(-600),
            activity: .running,
            phase: phase,
            steps: 1_800,
            distanceMeters: 1_650,
            activeCalories: 150,
            route: route
        )
    }

    private func session(_ answer: @escaping @Sendable (PhoneSessionCommand) async throws -> Bool = { _ in true })
        -> WatchPhoneSession {
        WatchPhoneSession(sender: PhoneCommandSender(send: answer))
    }

    // MARK: - What is shown

    /// A context and a live message can carry the session in either order.
    @Test("The newest state wins")
    func newestWins() {
        let sut = session()
        sut.receive(snapshot(sentAgo: 0), at: now)
        sut.receive(snapshot(.paused, sentAgo: 5), at: now)
        #expect(sut.snapshot?.phase == .active)
    }

    /// The iPhone sends the route when it grew, the figures every time
    /// (#1585).
    @Test("A state that comes without its route keeps the route held")
    func routeIsKept() {
        let route = [MirroredRoutePortion(activity: .running, coordinates: [
            Coordinate(latitude: 48.85, longitude: 2.35), Coordinate(latitude: 48.86, longitude: 2.35)
        ])]
        let sut = session()
        sut.receive(snapshot(sentAgo: 3, route: route), at: now)
        var figures = snapshot()
        figures.steps = 1_900
        figures.keepsRoute = true
        sut.receive(figures, at: now)
        #expect(sut.snapshot?.steps == 1_900)
        #expect(sut.snapshot?.route == route)

        // A state with a route of its own replaces it.
        sut.receive(snapshot(.paused, sentAgo: -1), at: now)
        #expect(sut.snapshot?.route.isEmpty == true)
    }

    @Test("No session from the phone clears what was shown")
    func noSessionClears() {
        let sut = session()
        sut.receive(snapshot(), at: now)
        sut.receive(nil, at: now)
        #expect(sut.shown(at: now) == nil)
    }

    @Test("An ended session is not shown")
    func endedIsHidden() {
        let sut = session()
        sut.receive(snapshot(.ended), at: now)
        #expect(sut.shown(at: now) == nil)
    }

    /// The phone app killed mid-walk never says it ended.
    @Test("A session the phone stopped telling of goes stale")
    func staleIsHidden() {
        let sut = session()
        sut.receive(snapshot(), at: now)
        #expect(sut.shown(at: now.addingTimeInterval(WatchPhoneSession.staleAfter)) != nil)
        #expect(sut.shown(at: now.addingTimeInterval(WatchPhoneSession.staleAfter + 1)) == nil)
    }

    @Test("A pause is told once, so its silence lasts longer (#1008)")
    func pausedStaysLonger() {
        let sut = session()
        sut.receive(snapshot(.paused), at: now)
        #expect(sut.shown(at: now.addingTimeInterval(WatchPhoneSession.staleAfter + 1)) != nil)
        #expect(sut.shown(at: now.addingTimeInterval(WatchPhoneSession.pausedStaleAfter + 1)) == nil)
    }

    @Test("« Masquer » is offered once the phone is quiet, and hides until it speaks again (#1008)")
    func hideUntilTheNextWord() {
        let sut = session()
        sut.receive(snapshot(sentAgo: 30), at: now)
        #expect(sut.isQuiet(at: now.addingTimeInterval(-25)) == false)
        #expect(sut.isQuiet(at: now))

        sut.hide()
        #expect(sut.shown(at: now) == nil)
        #expect(sut.isQuiet(at: now) == false)

        sut.receive(snapshot(), at: now)
        #expect(sut.shown(at: now) != nil)
    }

    // MARK: - In the wrist's own types

    @Test("The figures are the phone's, with no heart rate")
    func metrics() {
        let metrics = snapshot().metrics
        #expect(metrics.steps == 1_800)
        #expect(metrics.distanceMeters == 1_650)
        #expect(metrics.activeCalories == 150)
        #expect(metrics.heartRate == nil)
        #expect(metrics.activity == .running)
        #expect(metrics.elapsed(at: now.addingTimeInterval(30)) == 630)
        #expect(snapshot(.paused).metrics.elapsed(at: now.addingTimeInterval(30)) == 600)
    }

    /// The state carries no live pace: a dash was the page's biggest figure.
    @Test("The board's pace is the outing's average, said as one, and the pause is said")
    func averagePaceAndPause() throws {
        let metrics = snapshot().metrics
        // 600 s over 1,65 km.
        #expect(try #require(metrics.recentPaceSecondsPerKm).rounded() == 364)
        #expect(metrics.paceIsAverage)
        #expect(!metrics.isPaused)
        let board = try #require(metrics.board(locale: Locale(identifier: "fr_FR")))
        #expect(board.leading.unit == "allure moy. /km")
        // U+2014 is the board's sign for a figure it does not have.
        #expect(board.leading.value != .text("\u{2014}"))
        #expect(board.trailing.unit == "km")

        let paused = snapshot(.paused).metrics
        #expect(paused.isPaused)
        #expect(paused.timerBasis == nil)
    }

    @Test("Too short a distance gives no pace rather than a false one")
    func noPaceOverAFewMetres() {
        var short = snapshot()
        short.distanceMeters = 20
        #expect(short.metrics.recentPaceSecondsPerKm == nil)
    }

    // MARK: - The end

    @Test("An end the phone tells while its session is shown counts, once")
    func endIsTold() {
        let sut = session()
        sut.receive(snapshot(sentAgo: 5), at: now)
        #expect(sut.endings == 0)

        sut.receive(snapshot(.ended), at: now)
        #expect(sut.endings == 1)
        // The same end told again, by the context after the live message.
        sut.receive(snapshot(.ended), at: now)
        sut.receive(nil, at: now)
        #expect(sut.endings == 1)

        sut.receive(snapshot(), at: now.addingTimeInterval(60))
        sut.receive(nil, at: now.addingTimeInterval(60))
        #expect(sut.endings == 2)
    }

    @Test("A session gone stale or hidden ends without a word")
    func silentEnds() {
        let stale = session()
        stale.receive(snapshot(), at: now)
        stale.receive(nil, at: now.addingTimeInterval(WatchPhoneSession.staleAfter + 1))
        #expect(stale.endings == 0)

        let hidden = session()
        hidden.receive(snapshot(sentAgo: 30), at: now)
        hidden.hide()
        hidden.receive(nil, at: now)
        #expect(hidden.endings == 0)

        // An end with nothing before it: the app was opened after the outing.
        let late = session()
        late.receive(snapshot(.ended), at: now)
        #expect(late.endings == 0)
    }

    @Test("The end's notice is felt as a stop and said, a pick-up is not said again")
    func endNotice() {
        #expect(WatchSessionNotice.phoneSessionEnded(1).text == "Séance de l'iPhone terminée")
        #expect(WatchSessionNotice.phoneSessionEnded(1).haptic == .stop)
        #expect(WatchSessionNotice.phoneSessionEnded(1).isAnnounced)
        #expect(WatchSessionNotice.phoneSessionEnded(1) != .phoneSessionEnded(2))
        #expect(WatchSessionNotice.lowBattery(isOuting: true).isAnnounced)
        #expect(!WatchSessionNotice.resumed.isAnnounced)
    }

    @Test("A route keeps the portions that make a line, with stable identities")
    func routePortions() {
        let line = [Coordinate(latitude: 44.83, longitude: -0.57), Coordinate(latitude: 44.84, longitude: -0.58)]
        let route = [
            MirroredRoutePortion(activity: .walking, coordinates: line),
            MirroredRoutePortion(activity: .running, coordinates: [line[0]])
        ]
        let portions = snapshot(route: route).routePortions
        #expect(portions.count == 1)
        #expect(portions.first?.activity == .walking)
        #expect(portions.first?.id == snapshot(route: route).routePortions.first?.id)
    }

    // MARK: - Commands

    @Test("A command the phone carries out leaves nothing to say")
    func commandDone() async {
        let sut = session { command in command == .pause }
        await sut.send(.pause)
        #expect(sut.errorMessage == nil)
        #expect(!sut.isSending)
    }

    /// The phone's own button got there first.
    @Test("A command the phone could not obey is said on screen")
    func commandRefused() async {
        let sut = session { _ in false }
        await sut.send(.stop)
        #expect(sut.errorMessage != nil)
    }

    @Test("A phone out of reach is said on screen")
    func phoneUnreachable() async {
        let sut = session { _ in throw Unreachable() }
        await sut.send(.pause)
        #expect(sut.errorMessage != nil)
    }
}
