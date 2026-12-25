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
/// the music comes back up after each announcement (#1182). It is released
/// when the last line's sound has really been played out, the engine of
/// `SpokenPlayback` stopped (#1358): the synthesizer's own end came while its
/// output still ran, and the refused deactivation left the music paused.
///
/// **The watch asks for the music's route** (#1286). With the default route
/// sharing policy watchOS plays an app on the watch's speaker, AirPods or not:
/// only a `.longFormAudio` session reaches the earphones the music plays in.
/// That policy is exclusive — no `.duckOthers`, so the music pauses for the
/// line instead of lowering — and it is activated asynchronously, which may
/// ask for a route. When it cannot be had, the line is said on the speaker as
/// before, and `SpokenAudioRoute` keeps the next ones there for a while.
@MainActor
public final class SpokenAnnouncer {
    public static let shared = SpokenAnnouncer()

    private let clock: any Clock<Duration>
    private let playback: SpokenPlayback
    private var lines = SpokenLines()
    /// The session being given back after the last line, cancelled by a new one.
    private var release: Task<Void, Never>?
    #if os(watchOS)
    private var route = SpokenAudioRoute()
    #endif

    private init(clock: any Clock<Duration> = ContinuousClock()) {
        self.clock = clock
        playback = SpokenPlayback(clock: clock)
    }

    public func say(_ text: String) async {
        release?.cancel()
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
        utterance.voice = Self.voice()
        await playback.play(utterance) { [weak self] in self?.lineEnded() }
    }

    /// A voice of the app's language, even where the region has none of its
    /// own (English in France); `nil`, the system's default, when the device
    /// has no voice for that language.
    private static func voice() -> AVSpeechSynthesisVoice? {
        SpokenVoice.language(
            for: .app,
            preferred: Locale.preferredLanguages,
            available: AVSpeechSynthesisVoice.speechVoices().map(\.language)
        )
        .flatMap(AVSpeechSynthesisVoice.init(language:))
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

    /// One line has been played out; when none is left, gives the sound back
    /// to the other apps so they rise again.
    private func lineEnded() {
        guard lines.end() else { return }
        playback.stop()
        release?.cancel()
        release = Task { await releaseSession() }
    }

    /// Deactivates the audio session, telling the other apps. The output is
    /// already stopped; should the session still be busy, it is tried again a
    /// little later (`SpokenSessionRelease`), never under a line begun meanwhile.
    private func releaseSession() async {
        var policy = SpokenSessionRelease()
        while !Task.isCancelled, lines.isIdle {
            let deactivation = Result {
                try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
            guard case let .failure(error) = deactivation else { return }
            let busy = (error as NSError).code == AVAudioSession.ErrorCode.isBusy.rawValue
            guard busy, let wait = policy.refused() else {
                FouleeLog.session.error(
                    "fin d'annonce vocale, \(policy.tries) essais : \(error.localizedDescription, privacy: .public)"
                )
                return
            }
            try? await clock.sleep(for: wait)
        }
    }
}
