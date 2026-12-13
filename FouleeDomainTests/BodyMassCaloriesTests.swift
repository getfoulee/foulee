import Foundation
@testable import FouleeDomain
import Testing

/// The iPhone's calorie estimate follows the weight read in Santé (#1030).
struct BodyMassCaloriesTests {
    private func walk(bodyMassKg: Double?) -> SessionRecord {
        var record = SessionRecord(startedAt: Date(timeIntervalSince1970: 0), elapsed: 1_800, steps: 4_000)
        record.bodyMassKg = bodyMassKg
        return record
    }

    @Test("Without a weight, the estimate is the 70 kg one it always was")
    func noWeightKeepsTheReference() {
        #expect(walk(bodyMassKg: nil).estimatedCalories == Int(4_000 * SessionActivity.walking.kcalPerStep))
        #expect(walk(bodyMassKg: 70).estimatedCalories == walk(bodyMassKg: nil).estimatedCalories)
    }

    @Test("A heavier body spends more, a lighter one less, in proportion")
    func scalesWithWeight() {
        let reference = Double(walk(bodyMassKg: nil).estimatedCalories)
        #expect(walk(bodyMassKg: 105).estimatedCalories == Int(4_000 * SessionActivity.walking.kcalPerStep * 1.5))
        #expect(Double(walk(bodyMassKg: 56).estimatedCalories) < reference)
    }

    @Test("A sport priced by the minute scales too")
    func perMinuteScales() throws {
        let sport = try #require(SessionActivity.allCases.first { $0.sport.descriptor.kcalPerMinute != nil })
        var record = SessionRecord(startedAt: Date(timeIntervalSince1970: 0), elapsed: 1_800, activity: sport)
        let perMinute = try #require(sport.sport.descriptor.kcalPerMinute)
        record.bodyMassKg = 140
        #expect(record.estimatedCalories == Int(30 * perMinute * 2))
    }

    @Test("A weight no body has is taken for a slip and ignored", arguments: [0.0, 12, 400])
    func implausibleWeightIgnored(weight: Double) {
        #expect(walk(bodyMassKg: weight).estimatedCalories == walk(bodyMassKg: nil).estimatedCalories)
    }
}
