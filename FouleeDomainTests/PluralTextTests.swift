import Foundation
import Testing
@testable import FouleeDomain

/// Counted nouns agree with their count, in French and in English (#1024).
@Suite("Plural texts")
struct PluralTextTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func oneSet() -> [StrengthSet] {
        [StrengthSet(
            exercise: StrengthExerciseID(rawValue: "bench-press"),
            reps: 10,
            loadKilograms: 40,
            start: start,
            end: start.addingTimeInterval(30)
        )]
    }

    @Test("One set is « 1 série » and « 1 exercice »")
    func french() {
        let figures = SessionFigures.strength(oneSet(), locale: Locale(identifier: "fr_FR"))
        #expect(figures.map(\.text).prefix(2) == ["1 série", "1 exercice"])
    }

    @Test("One set is « 1 set » in English")
    func english() {
        #expect(SessionFigures.strength(oneSet(), locale: Locale(identifier: "en_US")).first?.text == "1 set")
    }

    @Test("Two sets stay plural")
    func plural() {
        let sets = oneSet() + oneSet()
        #expect(SessionFigures.strength(sets, locale: Locale(identifier: "fr_FR")).first?.text == "2 séries")
    }
}
