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
///
/// **The watch asks for the music's route** (#1286). With the default route
/// sharing policy watchOS plays an app on the watch's speaker, AirPods or not:
/// only a `.longFormAudio` session reaches the earphones the music plays in.
/// That policy is exclusive — no `.duckOthers`, so the music pauses for the
/// line instead of lowering — and it is activated asynchronously, which may
/// ask for a route. When it cannot be had, the line is said on the speaker as
/// before, and `SpokenAudioRoute` keeps the next ones there for a while.
@MainActor
public final class SpokenAnnouncer: NSObject {
    public static let shared = SpokenAnnouncer()

    private let synthesizer = AVSpeechSynthesizer()
    private var lines = SpokenLines()
    #if os(watchOS)
    private var route = SpokenAudioRoute()
    #endif

    override private init() {
        super.init()
        synthesizer.delegate = self
    }

    public func say(_ text: String) async {
        lines.begin()
        #if os(watchOS)
        if route.output(at: .now) == .shared {
            if await activateSharedRoute() {
                route.accepted()
            } else {
                route.refused(at: .now)
                await activateLoweringOthers()
            }
        } else {
            await activateLoweringOthers()
        }
        #else
        await activateLoweringOthers()
        #endif
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: Locale.app.identifier)
        synthesizer.speak(utterance)
    }

    /// The device's current output, the other apps lowered meanwhile: the
    /// iPhone's route, the watch's speaker.
    private func activateLoweringOthers() async {
        _ = await FouleeLog.session.fallback("annonce vocale") {
            let session = AVAudioSession.sharedInstance()
            // The default policy named, or the watch's earlier long-form one
            // would stay.
            try session.setCategory(.playback, mode: .voicePrompt, policy: .default, options: [.duckOthers])
            try session.setActive(true)
        }
    }

    #if os(watchOS)
    /// The route the music plays on: the AirPods when they are connected to
    /// the watch. Whether it could be had.
    private func activateSharedRoute() async -> Bool {
        let activated = await FouleeLog.session.fallback("annonce vocale, sortie de la musique") {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, policy: .longFormAudio, options: [])
            return try await session.activate()
        }
        return activated == true
    }
    #endif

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
