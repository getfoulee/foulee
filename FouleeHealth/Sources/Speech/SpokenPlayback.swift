import AVFoundation
import FouleeDomain

/// Plays the announcements through an audio engine, so the end of a line is
/// the moment its sound has really been played out (#1358).
///
/// `AVSpeechSynthesizer` reports a spoken line finished while its own audio
/// output is still running: the audio session could not be deactivated then,
/// the other apps were never told, and the music the watch's long-form route
/// paused stayed paused. Here the synthesizer only renders the line; its
/// buffers go to a player node, the last one scheduled with
/// `.dataPlayedBack`, and the engine is stopped before the session is given
/// back.
@MainActor
final class SpokenPlayback {
    private let synthesizer = AVSpeechSynthesizer()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let clock: any Clock<Duration>
    /// What to call when each line in flight ends: once, by the player or by
    /// its deadline (`SpokenLineDeadline`), whichever comes first.
    private var playing: [Int: @MainActor () -> Void] = [:]
    private var nextLine = 0

    init(clock: any Clock<Duration>) {
        self.clock = clock
        engine.attach(player)
        // A route change stops the engine without finishing the lines it was
        // playing: they are flushed, so the session is still given back. The
        // playback lives as long as the app: the observer is never removed.
        _ = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.player.stop() }
        }
    }

    /// Renders and plays `utterance`, then calls `playedBack` once its sound
    /// is out — at once when it could not be played, and at its deadline at
    /// the latest.
    func play(_ utterance: AVSpeechUtterance, playedBack: @escaping @MainActor () -> Void) async {
        let line = nextLine
        nextLine += 1
        playing[line] = playedBack
        let buffers = await render(utterance)
        let scheduled = await FouleeLog.session.fallback("annonce vocale, lecture") {
            try schedule(buffers, line: line)
        }
        guard scheduled == true else { return end(line) }
        let frames = buffers.reduce(0) { $0 + Int($1.frameLength) }
        let deadline = SpokenLineDeadline.playback(frames: frames, sampleRate: buffers.first?.format.sampleRate ?? 0)
        Task { [clock] in
            try? await clock.sleep(for: deadline)
            if playing[line] != nil {
                FouleeLog.session.error("annonce vocale : fin de lecture jamais signalée")
            }
            end(line)
        }
    }

    /// Nothing is left to play: frees the output so the session can be
    /// deactivated.
    func stop() {
        player.stop()
        engine.stop()
    }

    private func end(_ line: Int) {
        playing.removeValue(forKey: line)?()
    }

    private func render(_ utterance: AVSpeechUtterance) async -> [AVAudioPCMBuffer] {
        let rendering = SpokenRendering()
        let deadline = Task { [clock] in
            guard (try? await clock.sleep(for: SpokenLineDeadline.rendering)) != nil else { return }
            if rendering.finish() {
                FouleeLog.session.error("annonce vocale : rendu jamais terminé")
            }
        }
        await withCheckedContinuation { (rendered: CheckedContinuation<Void, Never>) in
            rendering.start(rendered)
            synthesizer.write(utterance) { @Sendable buffer in rendering.keep(buffer) }
        }
        deadline.cancel()
        return rendering.buffers
    }

    /// Whether anything was scheduled.
    private func schedule(_ buffers: [AVAudioPCMBuffer], line: Int) throws -> Bool {
        guard let first = buffers.first else { return false }
        if !engine.isRunning {
            // Lines a stopped engine left behind end now, their callbacks with them.
            player.stop()
            let format = try Self.floatFormat(of: first.format)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            engine.prepare()
            try engine.start()
        }
        let format = player.outputFormat(forBus: 0)
        let converted = try buffers.map { try Self.converted($0, to: format) }
        for buffer in converted.dropLast() {
            player.scheduleBuffer(buffer, completionHandler: nil)
        }
        if let last = converted.last {
            player.scheduleBuffer(last, completionCallbackType: .dataPlayedBack) { @Sendable _ in
                Task { @MainActor in self.end(line) }
            }
        }
        player.play()
        return true
    }

    /// The synthesizer's format as the player plays it: 32-bit float, same
    /// rate and channels.
    private static func floatFormat(of format: AVAudioFormat) throws -> AVAudioFormat {
        guard let float = AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: format.channelCount)
        else { throw SpokenPlaybackError.unsupportedFormat }
        return float
    }

    private static func converted(_ buffer: AVAudioPCMBuffer, to format: AVAudioFormat) throws -> AVAudioPCMBuffer {
        guard buffer.format != format else { return buffer }
        guard let converter = AVAudioConverter(from: buffer.format, to: format),
              let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: buffer.frameLength)
        else { throw SpokenPlaybackError.unsupportedFormat }
        try converter.convert(to: output, from: buffer)
        return output
    }
}

nonisolated enum SpokenPlaybackError: Error {
    case unsupportedFormat
}

/// One line's rendered buffers, filled on the synthesizer's queue until its
/// empty last buffer or the rendering deadline. `@unchecked Sendable`: every
/// field is behind `lock`.
nonisolated private final class SpokenRendering: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [AVAudioPCMBuffer] = []
    private var finished = false
    private var waiting: CheckedContinuation<Void, Never>?

    var buffers: [AVAudioPCMBuffer] { lock.withLock { kept } }

    /// Resumes `rendered` once the line is over, at once if it already is.
    func start(_ rendered: CheckedContinuation<Void, Never>) {
        let over = lock.withLock {
            if !finished { waiting = rendered }
            return finished
        }
        if over { rendered.resume() }
    }

    func keep(_ buffer: AVAudioBuffer) {
        guard let pcm = buffer as? AVAudioPCMBuffer, pcm.frameLength > 0 else {
            finish()
            return
        }
        lock.withLock {
            if !finished { kept.append(pcm) }
        }
    }

    /// Ends the line; whether it was still being rendered.
    @discardableResult
    func finish() -> Bool {
        let (ended, rendered) = lock.withLock { () -> (Bool, CheckedContinuation<Void, Never>?) in
            guard !finished else { return (false, nil) }
            finished = true
            defer { waiting = nil }
            return (true, waiting)
        }
        rendered?.resume()
        return ended
    }
}
