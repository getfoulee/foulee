import FouleeDomain
import Foundation

/// The hidden recorder of #727: with the switch on, every reading the outing's
/// sensors give — the detection's, the barometer's, the GPS's — and every
/// pause goes into a `DetectionTrace`, sent to the iPhone when the outing ends.
///
/// Off for everyone but the person testing the detection: the switch is a
/// hidden one on the iPhone, carried by `WatchSyncPayload`. Owned by
/// `WatchWorkoutStore`, which tells it the pauses and the GPS fixes.
final class WatchTraceRecorder {
    /// The trace under way; `nil` with the switch off or between outings.
    private(set) var trace: DetectionTrace?
    /// Where a finished trace goes: the iPhone, through WatchConnectivity.
    var send: (DetectionTrace) -> Void = DetectionTraceTransfer.send
    /// Whether the iPhone's hidden switch is on, read as each outing starts.
    var isOn: () -> Bool = { WatchSyncStore.read()?.recordsDetectionTraces == true }
    private let detection: WatchActivityDetection
    private let climb: WatchClimbStore

    init(detection: WatchActivityDetection, climb: WatchClimbStore) {
        self.detection = detection
        self.climb = climb
    }

    /// Opens a trace for an outing of `activity`, if the switch is on.
    func start(activity: SessionActivity, at date: Date) {
        finish()
        guard isOn() else { return }
        trace = DetectionTrace(
            title: "",
            startedAt: date,
            startedAs: activity,
            hasPedometerRhythm: detection.hasPedometerRhythm,
            events: []
        )
        detection.onReading = { [weak self] event in self?.trace?.record(event) }
        climb.onRecord = { [weak self] elevation, date in self?.trace?.record(.altitude(at: date, elevation)) }
    }

    /// One event into the trace under way; nothing without one.
    func record(_ event: DetectionTrace.Event) {
        trace?.record(event)
    }

    /// Send what was recorded, if anything, and stop listening. Idempotent.
    func finish() {
        detection.onReading = nil
        climb.onRecord = nil
        guard let trace else { return }
        self.trace = nil
        send(trace)
    }
}
