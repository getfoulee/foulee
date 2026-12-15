import AVFoundation
import FouleeDomain

/// Says a session's announcements aloud, on the iPhone and on the watch
/// (#1051, #1143): each kilometre, the pause, the resume and, on the watch,
/// each interval step. In the earphones when they are connected to the
/// device, the other audio lowered meanwhile.
///
/// Only the device that records the session speaks: the watch for its own
/// sessions (the iPhone's mirror carries no kilometre), the iPhone for its
/// own (the watch is then only a remote). The two never talk over each other.
///
/// `.duckOthers` lowers the other apps for as long as Foulée's audio session
/// is active, so the session is released once the last queued line is said:
/// the music comes back up after each announcement (#1182).
@MainActor
public final class SpokenAnnouncer: NSObject {
    public static let shared = SpokenAnnouncer()

    private let synthesizer = AVSpeechSynthesizer()
    private var lines = SpokenLines()

    override private init() {
        super.init()
        synthesizer.delegate = self
    }

    public func say(_ text: String) async {
        lines.begin()
        _ = await FouleeLog.session.fallback("annonce vocale") {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers])
            try session.setActive(true)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: Locale.app.identifier)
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

extension SpokenAnnouncer: AVSpeechSynthesizerDelegate {
    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in await self.lineEnded() }
    }

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in await self.lineEnded() }
    }
}
