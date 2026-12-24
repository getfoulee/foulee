import FouleeDomain
import Foundation

/// The heart rate on screen is the wearer's now, or nothing: a sensor that
/// left the skin stops sending, and its last reading is shown only for
/// `HeartRateReading.maximumAge`.
extension WatchWorkoutStore {
    /// The sensor's last reading while it is fresh, with its zone, and one
    /// more point of the curve; a dash and no zone once it is stale.
    func applyHeartRate(to metrics: inout WatchWorkoutMetrics, zone: LiveHeartRateZone?, at now: Date) {
        let bpm = lastHeartRate?.bpm(at: now)
        metrics.heartRate = bpm
        metrics.heartRateZone = bpm == nil ? nil : zone?.number
        metrics.heartRateZoneBands = zone?.bands ?? []
        if let bpm { heartRateTrace.record(bpm, at: now) }
        metrics.heartRateTrace = heartRateTrace.readings
    }

    /// Takes a stale reading off the screen between two batches: a refresh
    /// has no builder to read, but it knows the time.
    func expireHeartRate(in metrics: inout WatchWorkoutMetrics, at now: Date) {
        guard let last = lastHeartRate, last.bpm(at: now) == nil else { return }
        metrics.heartRate = nil
        metrics.heartRateZone = nil
    }
}
