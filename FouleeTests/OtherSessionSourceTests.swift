import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The résumé's read of the sessions, with fakes in place of the sources: no
/// Garmin watch is involved.
@Suite("Other session sources")
struct OtherSessionSourceTests {
    private static let noon = Date(timeIntervalSince1970: 1_760_961_600)

    private static func workout(
        at start: Date,
        minutes: Double = 30,
        origin: WorkoutSummary.Origin = .foulee
    ) -> WorkoutSummary {
        WorkoutSummary(
            id: UUID(), startedAt: start, endedAt: start.addingTimeInterval(minutes * 60),
            durationSeconds: minutes * 60, distanceKm: 3, activeCalories: 150,
            sourceName: "Foulée", activity: .walking, origin: origin
        )
    }

    private static func source(
        _ sessions: [WorkoutSummary],
        route: [RouteSegment] = []
    ) -> OtherSessionSource {
        OtherSessionSource(sessions: { _, _, _ in sessions }, route: { _ in route })
    }

    @Test("The sessions of every source join Santé's, newest first")
    func joinsEverySource() {
        let morning = Self.workout(at: Self.noon.addingTimeInterval(-4 * 3_600))
        let evening = Self.workout(at: Self.noon.addingTimeInterval(6 * 3_600))
        let lunch = Self.workout(at: Self.noon, origin: .garminPending)
        let afternoon = Self.workout(at: Self.noon.addingTimeInterval(3 * 3_600), origin: .otherSource)

        let rows = sessions(
            [morning, evening], daysBack: 7, now: Self.noon,
            others: [Self.source([lunch]), Self.source([afternoon])]
        )
        #expect(rows.map(\.id) == [evening, afternoon, lunch, morning].map(\.id))
    }

    @Test("Without another source, Santé's sessions stand alone")
    func santeAlone() {
        let morning = Self.workout(at: Self.noon.addingTimeInterval(-4 * 3_600))
        let evening = Self.workout(at: Self.noon.addingTimeInterval(6 * 3_600))
        #expect(sessions([morning, evening], daysBack: 7, now: Self.noon, others: []).map(\.id) == [evening.id, morning.id])
    }

    @Test("A source is asked with Santé's sessions, the window of the read and its date")
    func sourceSeesTheRead() throws {
        let morning = Self.workout(at: Self.noon.addingTimeInterval(-4 * 3_600))
        nonisolated struct Call: Sendable {
            var sessions: [WorkoutSummary]
            var window: Range<Date>
            var now: Date
        }
        let asked = LockedRef<[Call]>([])
        let spy = OtherSessionSource(
            sessions: { healthKit, window, now in
                asked.set(asked.value + [Call(sessions: healthKit, window: window, now: now)])
                return []
            },
            route: { _ in [] }
        )

        _ = sessions([morning], daysBack: 7, now: Self.noon, others: [spy])
        let call = try #require(asked.value.first)
        #expect(asked.value.count == 1)
        #expect(call.sessions == [morning])
        #expect(call.window == Calendar.current.recentDays(7, endingOn: Self.noon))
        #expect(call.now == Self.noon)
    }

    @Test("The detail of a row Santé has nothing for draws the route its source holds")
    func summaryOnlyDetailRoute() {
        let row = Self.workout(at: Self.noon, origin: .garminPending)
        let route = [RouteSegment(id: row.id, activity: .walking, coordinates: [
            Coordinate(latitude: 48.84, longitude: 2.35), Coordinate(latitude: 48.841, longitude: 2.35)
        ])]

        let detail = summaryOnlyDetail(of: row, others: [Self.source([]), Self.source([], route: route)])
        #expect(detail.route == route)
        #expect(detail.summary == row)
        #expect(detail.heartRateSamples.isEmpty)
        #expect(summaryOnlyDetail(of: row, others: []).route.isEmpty)
    }

    @Test("A pending Garmin outing is a session of its source until Santé covers it")
    func garminPendingSource() async throws {
        try await withSessionData { storage, _ in
            let walk = [Coordinate(latitude: 48.84, longitude: 2.35), Coordinate(latitude: 48.841, longitude: 2.35)]
            var outing = GarminSessionSummary(
                activity: .running, startedAt: Self.noon, endedAt: Self.noon.addingTimeInterval(1_800),
                durationSeconds: 1_800, distanceMeters: 5_000, steps: 5_200
            )
            outing.route = walk
            GarminPendingOutingStore.add(outing, to: storage)
            let source = OtherSessionSource.garminPending(storage: storage)
            let later = Self.noon.addingTimeInterval(7_200)

            let rows = sessions([], daysBack: 7, now: later, others: [source])
            let row = try #require(rows.first)
            #expect(rows.count == 1)
            #expect(row.origin == .garminPending)
            #expect(row.startedAt == outing.startedAt)
            #expect(summaryOnlyDetail(of: row, others: [source]).route.map(\.coordinates) == [walk])

            // Garmin Connect wrote it to Santé: the source lets it go.
            let written = Self.workout(at: Self.noon, origin: .otherSource)
            #expect(sessions([written], daysBack: 7, now: later, others: [source]).map(\.id) == [written.id])
            #expect(GarminPendingOutingStore.read(from: storage).isEmpty)
            #expect(summaryOnlyDetail(of: row, others: [source]).route.isEmpty)
        }
    }
}
