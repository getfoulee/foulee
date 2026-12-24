import FouleeHealth
import FouleeDomain
import Foundation

/// The outing's climb and descent over time (issues #535, #564): the screen
/// reads its total, and each leg's workout is stamped with its own share as
/// it is saved.
///
/// Spans every leg, as the route does: a change of sport is not a change of
/// slope. **Writes nothing itself**, and whatever happens here, the outing
/// goes on.
final class WatchClimbStore {
    private(set) var trail = ClimbTrail()
    /// The runs down the slope so far, for a sport that counts them (#755).
    private(set) var runs = SkiRunCounter()
    /// Hears each reading, for a trace (#727).
    var onRecord: ((Elevation, Date) -> Void)?

    private let source: AltitudeClient
    private var recording: Task<Void, Never>?
    /// What dates each reading, and whether this outing reads the barometer.
    private var clock: (@MainActor () -> Date)?

    init(source: AltitudeClient = .live) {
        self.source = source
    }

    /// Start a fresh climb, each reading dated by `clock`; without
    /// `measuring`, the climb stays at zero and the barometer closed (#1043).
    func start(clock: @escaping @MainActor () -> Date, measuring: Bool = true) {
        stop()
        trail = ClimbTrail()
        runs = SkiRunCounter()
        guard measuring else { return }
        self.clock = clock
        open()
    }

    /// A pause closes the barometer, and the resume opens it again: what the
    /// altitude does meanwhile is neither climbed nor descended, and the
    /// sensor is not read for nobody. Nothing to do for an outing that does
    /// not measure its climb.
    func setPaused(_ paused: Bool) {
        guard clock != nil, paused != (recording == nil) else { return }
        if paused {
            recording?.cancel()
            recording = nil
        } else {
            open()
        }
    }

    /// Opens the barometer. Each opening counts from zero, so its readings
    /// add to what the outing had climbed before it.
    private func open() {
        guard let clock else { return }
        let before = trail.total
        recording = Task { [weak self, source] in
            for await elevation in source.updates() {
                self?.record(before + elevation, at: clock())
            }
        }
    }

    /// The outing's climb and descent as of `date`.
    func record(_ elevation: Elevation, at date: Date) {
        trail.record(elevation, at: date)
        runs.record(trail.total)
        onRecord?(elevation, date)
    }

    /// Stop measuring and keep what was climbed. Idempotent.
    func stop() {
        recording?.cancel()
        recording = nil
        clock = nil
    }
}
