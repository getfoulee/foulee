import FouleeDomain
import FouleeLiveActivityModel
import Foundation
import Testing

/// What the sport-aware Live Activity draws (#732), and that its payload
/// survives a build that knows more or less than this one.
@Suite("Session Live Activity attributes")
struct SessionActivityAttributesTests {
    private let state = SessionActivityState(
        timerBasis: Date(timeIntervalSinceReferenceDate: 0),
        pausedAt: nil,
        elapsed: 600,
        steps: 2_480,
        distanceKm: 1.83,
        activeCalories: 108
    )

    @Test(
        "A walk and a run draw what they always did",
        arguments: SessionActivity.allCases.filter {
            $0.sport.descriptor.location == .outdoor && $0.sport.descriptor.family == .onFoot
        }
    )
    func walkAndRun(activity: SessionActivity) {
        let attributes = SessionActivityAttributes(goalMinutes: 30, activity: activity)
        #expect(attributes.metrics == [.steps, .distance, .calories])
        #expect(attributes.showsElevation)
        #expect(attributes.headlineMetric == .distance)
        #expect(attributes.cellMetrics == [.steps, .calories])
        // A run's pace takes the steps' place (#1214), a trail's climb has
        // its own line (#1230): only a walk keeps its steps.
        #expect(attributes.rowMetrics == (activity == .walking ? [.steps, .distance] : [.distance]))
    }

    @Test(
        "An indoor session draws its calories alone, with no climb (#745)",
        arguments: SessionActivity.allCases.filter { $0.sport.descriptor.family == .training }
    )
    func indoorSession(activity: SessionActivity) {
        let attributes = SessionActivityAttributes(goalMinutes: 30, activity: activity)
        #expect(attributes.metrics == [.calories])
        #expect(attributes.showsElevation == false)
        #expect(attributes.headlineMetric == .calories)
    }

    @Test("An unnamed outing draws a walk's figures as « Ta séance »")
    func unnamedOuting() {
        let attributes = SessionActivityAttributes(goalMinutes: 30, activity: nil)
        #expect(attributes.metrics == [.steps, .distance, .calories])
        #expect(attributes.title(isPaused: false) == "Ta séance")
        #expect(attributes.glyph == ActivityGlyph.mixedCardio)
    }

    @Test("A sport without a distance never draws one")
    func withoutDistance() {
        let attributes = SessionActivityAttributes(goalMinutes: 30, activity: nil, metrics: [.calories], showsElevation: false)
        #expect(attributes.headlineMetric == .calories)
        #expect(attributes.cellMetrics.isEmpty)
        #expect(attributes.rowMetrics == [.calories])
        #expect(attributes.rowMetrics.map(state.text(for:)) == ["108 kcal"])
    }

    @Test("The legacy attributes draw the same figures as a walk")
    func legacyAttributes() {
        let legacy = WalkActivityAttributes(goalMinutes: 30, activity: .running)
        #expect(legacy.metrics == SessionActivityAttributes(goalMinutes: 30, activity: .running).metrics)
        #expect(legacy.title(isPaused: true) == SessionActivityAttributes(goalMinutes: 30, activity: .running).title(isPaused: true))
    }

    @Test("Calories a source does not state read « — », never 0")
    func missingCalories() {
        var garmin = state
        garmin.activeCalories = nil
        #expect(garmin.text(for: .calories) == "— kcal")
        #expect(garmin.valueText(for: .calories) == "—")
    }

    @Test("The attributes survive the round trip, in JSON and in a property list")
    func roundTrip() throws {
        let attributes = SessionActivityAttributes(goalMinutes: 45, activity: .running)
        let json = try JSONDecoder().decode(SessionActivityAttributes.self, from: JSONEncoder().encode(attributes))
        let plist = try PropertyListDecoder().decode(
            SessionActivityAttributes.self,
            from: PropertyListEncoder().encode(attributes)
        )
        #expect(json.goalMinutes == 45)
        #expect(json.activity == .running)
        #expect(json.metrics == attributes.metrics)
        #expect(plist.metrics == attributes.metrics)
        #expect(plist.showsElevation)
    }

    @Test("A sport or a figure from a later build is left out, not fatal")
    func laterBuild() throws {
        let json = #"{"goalMinutes": 30, "activity": "natation", "metrics": ["laps", "calories"], "showsElevation": false}"#
        let decoded = try JSONDecoder().decode(SessionActivityAttributes.self, from: Data(json.utf8))
        #expect(decoded.activity == nil)
        #expect(decoded.metrics == [.calories])
    }

    @Test("« Masquer les chiffres » travels with the attributes, off for an older payload (#717)")
    func hidesFiguresWhenLocked() throws {
        let hidden = SessionActivityAttributes(goalMinutes: 30, activity: .walking, hidesFiguresWhenLocked: true)
        let decoded = try JSONDecoder().decode(SessionActivityAttributes.self, from: JSONEncoder().encode(hidden))
        #expect(decoded.hidesFiguresWhenLocked)
        let older = #"{"goalMinutes": 30, "activity": "walking", "metrics": ["steps"], "showsElevation": true}"#
        let legacy = try JSONDecoder().decode(SessionActivityAttributes.self, from: Data(older.utf8))
        #expect(legacy.hidesFiguresWhenLocked == false)
        #expect(SessionActivityAttributes(goalMinutes: 30, activity: .walking).hidesFiguresWhenLocked == false)
    }

    @Test("A payload without its goal is corrupt and refused")
    func missingGoal() {
        let json = #"{"activity": "walking", "metrics": ["steps"]}"#
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(SessionActivityAttributes.self, from: Data(json.utf8))
        }
    }

    @Test("A ride's Lock Screen row adds its average speed once it has one (#750)")
    func rideShowsItsSpeed() {
        let ride = SessionActivityAttributes(goalMinutes: 30, activity: .cycling)
        #expect(ride.showsSpeed)
        #expect(ride.metrics == [.distance, .calories])
        let state = SessionActivityState(
            timerBasis: Date(timeIntervalSinceReferenceDate: 0),
            pausedAt: nil,
            elapsed: 1_800,
            steps: 0,
            distanceKm: 12,
            activeCalories: 180
        )
        #expect(ride.rowTexts(state).last == "24\u{00A0}km/h")
        #expect(SessionActivityAttributes(goalMinutes: 30, activity: .walking).showsSpeed == false)
        #expect(SessionActivityAttributes(goalMinutes: 30, activity: .walking).rowTexts(state).count == 2)
    }

    @Test("A run tells its pace in its steps' place (#1214)")
    func runPace() {
        var paced = state
        paced.recentPaceSecondsPerKm = 332
        let run = SessionActivityAttributes(goalMinutes: 30, activity: .running)
        #expect(run.showsPace)
        #expect(run.rowMetrics == [.distance])
        #expect(run.rowTexts(paced).count == 2)
        #expect(run.rowTexts(state).last == "—")
        let walk = SessionActivityAttributes(goalMinutes: 30, activity: .walking)
        #expect(!walk.showsPace)
        #expect(walk.rowMetrics == [.steps, .distance])
    }

    @Test("The ring counts the minutes left to the goal (#1214)")
    func minutesLeft() {
        let attributes = SessionActivityAttributes(goalMinutes: 30, activity: .walking)
        #expect(attributes.minutesLeft(state) == 20)
        #expect(!attributes.isGoalReached(state))
        #expect(attributes.goalReachedAt(state) == Date(timeIntervalSinceReferenceDate: 1_800))
        var done = state
        done.elapsed = 1_830
        #expect(attributes.minutesLeft(done) == 0)
        #expect(attributes.isGoalReached(done))
    }

    @Test("The ring counts down from the minutes already made today (#1311)")
    func minutesLeftCountsTheDay() throws {
        var attributes = SessionActivityAttributes(goalMinutes: 30, activity: .walking)
        attributes.minutesBefore = 15
        #expect(attributes.minutesLeft(state) == 5)
        #expect(!attributes.isGoalReached(state))
        #expect(attributes.goalReachedAt(state) == Date(timeIntervalSinceReferenceDate: 900))
        #expect(abs(attributes.goalProgress(state) - 1_500.0 / 1_800) < 0.000_1)
        let decoded = try JSONDecoder().decode(SessionActivityAttributes.self, from: JSONEncoder().encode(attributes))
        #expect(decoded.minutesBefore == 15)
        let older = #"{"goalMinutes":30,"metrics":["steps"],"showsElevation":false}"#
        #expect(try JSONDecoder().decode(SessionActivityAttributes.self, from: Data(older.utf8)).minutesBefore == 0)
    }

    @Test("The pause button survives the payload, and an older one draws none (#1317)")
    func offersPause() throws {
        var attributes = SessionActivityAttributes(goalMinutes: 30, activity: .walking)
        #expect(!attributes.offersPause)
        attributes.offersPause = true
        let decoded = try JSONDecoder().decode(SessionActivityAttributes.self, from: JSONEncoder().encode(attributes))
        #expect(decoded.offersPause)
        let older = #"{"goalMinutes":30,"metrics":["steps"],"showsElevation":false}"#
        #expect(try !JSONDecoder().decode(SessionActivityAttributes.self, from: Data(older.utf8)).offersPause)
    }

    @Test("Each sport's Lock Screen row (#1230)")
    func rowPerSport() {
        #expect(SessionActivityAttributes(goalMinutes: 30, activity: .cycling).rowMetrics == [.distance])
        #expect(SessionActivityAttributes(goalMinutes: 30, activity: .cycling).rowTexts(state).count == 2)
        #expect(SessionActivityAttributes(goalMinutes: 30, activity: .hiking).rowMetrics == [.distance])
        #expect(!SessionActivityAttributes(goalMinutes: 30, activity: .trailRunning).showsPace)
        #expect(SessionActivityAttributes(goalMinutes: 30, activity: .strength).rowMetrics == [.calories])
    }
}
