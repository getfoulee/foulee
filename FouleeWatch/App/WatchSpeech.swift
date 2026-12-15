import AVFoundation
import FouleeDomain

/// Says a line aloud during a session: each kilometre (#1051), the pause,
/// the resume and each interval step (#1143). In the earphones when they are
/// connected, the other audio lowered meanwhile. Only when the iPhone's
/// « Annoncer les kilomètres et les étapes » is on.
///
/// `.duckOthers` lowers the other apps for as long as Foulée's audio session
/// is active, so the session is released once the last queued line is said:
/// the music comes back up after each announcement (#1182).
@MainActor
final class WatchSpeech: NSObject {
    static let shared = WatchSpeech()

    private let synthesizer = AVSpeechSynthesizer()
    private var lines = SpokenLines()

    override private init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Whether the announcements are on, from the iPhone's settings.
    static var isEnabled: Bool { WatchSyncStore.read()?.announcesKilometres == true }

    func say(_ text: String) async {
        guard Self.isEnabled else { return }
        lines.begin()
        _ = await FouleeLog.session.fallback("annonce vocale") {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers])
            try session.setActive(true)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: Locale.current.identifier)
        synthesizer.speak(utterance)
    }

    /// One line is over; when none is left, gives the sound back to the other
    /// apps so they rise again.
    private func lineEnded() async {
        guard lines.end(), !synthesizer.isSpeaking else { return }
        _ = await FouleeLog.session.fallback("fin d'annonce vocale") {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

extension WatchSpeech: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in await self.lineEnded() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in await self.lineEnded() }
    }
}

/// Counts the lines handed to the synthesizer and not yet finished or
/// cancelled, so the audio session is released only after the last one.
struct SpokenLines {
    private var pending = 0

    mutating func begin() { pending += 1 }

    /// Whether this was the last line in flight.
    mutating func end() -> Bool {
        pending = max(0, pending - 1)
        return pending == 0
    }
}
