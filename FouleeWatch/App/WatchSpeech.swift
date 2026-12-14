import AVFoundation
import FouleeDomain

/// Says a line aloud during a session: each kilometre (#1051), the pause,
/// the resume and each interval step (#1143). In the earphones when they are
/// connected, the other audio lowered meanwhile. Only when the iPhone's
/// « Annoncer les kilomètres et les étapes » is on.
@MainActor
final class WatchSpeech {
    static let shared = WatchSpeech()

    private let synthesizer = AVSpeechSynthesizer()

    /// Whether the announcements are on, from the iPhone's settings.
    static var isEnabled: Bool { WatchSyncStore.read()?.announcesKilometres == true }

    func say(_ text: String) async {
        guard Self.isEnabled else { return }
        _ = await FouleeLog.session.fallback("annonce vocale") {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .voicePrompt, options: [.duckOthers])
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: Locale.current.identifier)
        synthesizer.speak(utterance)
    }
}
