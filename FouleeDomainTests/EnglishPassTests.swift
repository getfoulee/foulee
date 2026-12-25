import Foundation
import Testing
@testable import FouleeDomain

/// Whole sentences from the catalog where a label used to be glued to a
/// figure, and a voice of the app's language (#1675).
@Suite("English pass")
struct EnglishPassTests {
    private let french = Locale(identifier: "fr_FR")
    private let american = Locale(identifier: "en_US")

    // MARK: - The voice of an announcement

    private let voices = ["de-DE", "en-AU", "en-GB", "en-US", "fr-CA", "fr-FR"]

    @Test("A locale that has a voice of its own gets it")
    func exactVoice() {
        #expect(SpokenVoice.language(for: french, preferred: ["fr-FR"], available: voices) == "fr-FR")
        #expect(SpokenVoice.language(for: american, preferred: ["en-US"], available: voices) == "en-US")
        #expect(SpokenVoice.language(for: Locale(identifier: "en_GB"), preferred: ["en-GB"], available: voices) == "en-GB")
    }

    /// English screens in France: « en-FR » names no voice.
    @Test("English in a French region is said by an English voice")
    func englishInFrance() {
        let locale = Locale(identifier: "en_FR")
        #expect(SpokenVoice.language(for: locale, preferred: ["en-FR", "fr-FR"], available: voices) == "en-US")
        // The English the person listed, when it has a voice.
        #expect(SpokenVoice.language(for: locale, preferred: ["en-GB", "fr-FR"], available: voices) == "en-GB")
        #expect(SpokenVoice.language(for: locale, preferred: ["fr-FR", "en-AU"], available: voices) == "en-AU")
        // Without the usual region's voice, another one of the language.
        #expect(SpokenVoice.language(for: locale, preferred: [], available: ["fr-FR", "en-IN", "en-AU"]) == "en-AU")
    }

    @Test("French in an American region is said by a French voice")
    func frenchInAmerica() {
        let locale = Locale(identifier: "fr_US")
        #expect(SpokenVoice.language(for: locale, preferred: ["fr-US", "en-US"], available: voices) == "fr-FR")
        #expect(SpokenVoice.language(for: locale, preferred: ["fr-CA"], available: voices) == "fr-CA")
    }

    @Test("Never a voice of another language: the system's default when the language has none")
    func noVoice() {
        #expect(SpokenVoice.language(for: Locale(identifier: "en_FR"), preferred: ["en-FR"], available: ["fr-FR", "de-DE"]) == nil)
        #expect(SpokenVoice.language(for: french, preferred: ["fr-FR"], available: []) == nil)
    }

    // MARK: - A split's stretches

    private let walk = KilometreSplit.Part(activity: .walking, meters: 480, duration: 300)
    private let run = KilometreSplit.Part(activity: .running, meters: 520, duration: 172.64)

    @Test("A stretch under the bar names its sport in a phrase of the catalog")
    func shareLine() {
        let split = KilometreSplit(kilometre: 2, duration: 472.64, parts: [walk, run])
        #expect(split.shareLine(of: walk) == "480 m · 10'25\" marche")
        #expect(split.shareLine(of: run) == "520 m · 5'32\" course")
        #expect(kitText("\("520 m · 5'32\"") course", locale: american) == "520 m · 5'32\" running")
        #expect(kitText("\("480 m · 10'25\"") marche", locale: american) == "480 m · 10'25\" walking")
    }

    @Test("VoiceOver hears metres in words, the sport and the pace in one sentence")
    func spokenShareLine() {
        let split = KilometreSplit(kilometre: 2, duration: 472.64, parts: [walk, run])
        #expect(plain(split.spokenShareLine(of: run, locale: french)) == "520 mètres de course à 5 minutes et 32 secondes par kilomètre")
        #expect(plain(split.spokenShareLine(of: run, locale: american)) == "520 meters running at 5 minutes, 32 seconds per kilometer")
        #expect(plain(split.spokenShareLine(of: walk, locale: american)) == "480 meters walking at 10 minutes, 25 seconds per kilometer")
        // Too short for a pace: the stretch alone.
        let short = KilometreSplit.Part(activity: .walking, meters: 30, duration: 20)
        #expect(split.spokenShareLine(of: short, locale: american) == "30 meters walking")
        let mile = KilometreSplit(kilometre: 2, duration: 850, parts: [walk, run], units: .us)
        #expect(plain(mile.spokenShareLine(of: run, locale: american)) == "0.3 miles running at 8 minutes, 54 seconds per mile")
    }

    // MARK: - The message of a shared picture

    private func outing(_ activity: RecordedActivity) -> WorkoutSummary {
        WorkoutSummary(
            id: UUID(), startedAt: .distantPast, endedAt: .distantPast, durationSeconds: 0,
            distanceKm: 0, activeCalories: 0, sourceName: "Foulée", activity: activity
        )
    }

    @Test("The share message is built on the sport's noun", arguments: [
        (SportID.walking, "Ma marche avec Foulée."),
        (.running, "Ma course avec Foulée."),
        (.cycling, "Ma sortie à vélo avec Foulée."),
        (.strength, "Ma séance de renfo avec Foulée."),
        (.elliptical, "Ma séance d'elliptique avec Foulée.")
    ])
    func shareMessage(sport: SportID, message: String) {
        #expect(outing(RecordedActivity(sport: sport)).shareMessage == message)
    }

    @Test("In English every sport's noun reads after « My »")
    func englishNouns() {
        func message(_ noun: LocalizedStringResource) -> String {
            kitText("Ma \(kitText(noun, locale: american)) avec Foulée.", locale: american)
        }
        #expect(message("marche") == "My walk with Foulée.")
        #expect(message("séance d'elliptique") == "My elliptical session with Foulée.")
        #expect(message("sortie à vélo") == "My ride with Foulée.")
        #expect(message("séance de renfo") == "My strength session with Foulée.")
        #expect(outing(.other).shareMessage == "Ma séance avec Foulée.")
    }
}
