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
        metrics.heartRateIsExternal = bpm != nil && heartRateSource.isSensor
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
        metrics.heartRateIsExternal = false
    }

    /// Learns who measures (#1220) once there is a reading. Shown from the
    /// next batch, which comes within seconds. Never holds the batch.
    func askHeartRateSource(at now: Date) {
        guard lastHeartRate != nil, heartRateSource.takeDue(at: now) else { return }
        Task { [isExternal = heartRateSource.isExternal, start = leg.startedAt] in
            heartRateSource.answer(await isExternal(start))
        }
    }
}
