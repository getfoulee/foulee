import Dependencies
import FouleeHealth
import Foundation

/// Says a line of the phone's session aloud (#1143), as an injectable
/// struct-of-closures so the tests hear what would be said.
nonisolated struct SpeechClient: Sendable {
    /// Whether « Annoncer les kilomètres et les étapes » is on.
    var isEnabled: @Sendable () -> Bool
    var say: @Sendable (String) async -> Void
}

nonisolated extension SpeechClient: DependencyKey {
    static let liveValue = SpeechClient(
        isEnabled: { UserDefaults.standard.bool(forKey: UserPreferences.announcesKilometresKey) },
        say: { text in await SpokenAnnouncer.shared.say(text) }
    )
    static let previewValue = SpeechClient(isEnabled: { false }, say: { _ in })
    static let testValue = previewValue
}

nonisolated extension DependencyValues {
    var speech: SpeechClient {
        get { self[SpeechClient.self] }
        set { self[SpeechClient.self] = newValue }
    }
}
