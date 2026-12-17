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

    init() {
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
    /// is out — at once when it could not be played.
    func play(_ utterance: AVSpeechUtterance, playedBack: @escaping @MainActor @Sendable () -> Void) async {
        let buffers = await render(utterance)
        let scheduled = await FouleeLog.session.fallback("annonce vocale, lecture") {
            try schedule(buffers, playedBack: playedBack)
        }
        if scheduled != true { playedBack() }
    }

    /// Nothing is left to play: frees the output so the session can be
    /// deactivated.
    func stop() {
        player.stop()
        engine.stop()
    }

    private func render(_ utterance: AVSpeechUtterance) async -> [AVAudioPCMBuffer] {
        let rendering = SpokenRendering()
        await withCheckedContinuation { (rendered: CheckedContinuation<Void, Never>) in
            synthesizer.write(utterance) { @Sendable buffer in
                if rendering.keep(buffer) { rendered.resume() }
            }
        }
        return rendering.buffers
    }

    /// Whether anything was scheduled.
    private func schedule(_ buffers: [AVAudioPCMBuffer], playedBack: @escaping @MainActor @Sendable () -> Void) throws -> Bool {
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
                Task { @MainActor in playedBack() }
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

/// One line's rendered buffers. `@unchecked Sendable`: written only by the
/// synthesizer's buffer callbacks, which come one after the other, and read
/// once the last one has resumed the caller.
nonisolated private final class SpokenRendering: @unchecked Sendable {
    private(set) var buffers: [AVAudioPCMBuffer] = []
    private var finished = false

    /// Keeps `buffer`; whether it was the empty one that ends the line, the
    /// first time only.
    func keep(_ buffer: AVAudioBuffer) -> Bool {
        guard !finished else { return false }
        if let pcm = buffer as? AVAudioPCMBuffer, pcm.frameLength > 0 {
            buffers.append(pcm)
            return false
        }
        finished = true
        return true
    }
}
