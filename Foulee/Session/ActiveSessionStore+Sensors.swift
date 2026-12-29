import FouleeDomain
import Foundation

/// What the sensors worn without a watch measure during the outing: a
/// heart-rate strap paired with the iPhone (#1222), a foot pod (#1223).
extension ActiveSessionStore {
    /// How often a foot pod's figures are taken: it sends them every second,
    /// and each one redraws the screen (#1479).
    static let strideInterval: TimeInterval = 2

    /// The heart rate, while a sensor states one: `nil` without a sensor, and
    /// once its last reading is too old to be the wearer's.
    var heartRate: Int? { lastHeartRate?.bpm(at: date.now) }

    /// The foot pod's figures still fresh.
    var stride: RunningSensorReading { lastStride.fresh(at: date.now) }

    /// The foot pod's pace, rounded as the sport shows it. It comes back to
    /// the iPhone's own once the pod is silent, or its wearer stands still.
    var stridePace: TimeInterval? {
        guard case .active(let session) = state else { return nil }
        return stride.pace.map { session.activity.quantised(pace: $0) }
    }

    /// Listens until the outing is over, its pauses included: a heart goes on
    /// beating at a red light. The foot pod only on foot.
    func listenToSensors(since start: Date, activity: SessionActivity) {
        stopListeningToSensors()
        sensorTasks = [Task { [liveHeartRate] in
            for await reading in liveHeartRate.readings(start) {
                self.lastHeartRate = reading
                self.liveActivity?.noteChange()
            }
        }]
        guard activity.sport.descriptor.family == .onFoot, let pod = runningSensor.chosen() else { return }
        sensorTasks.append(Task { [runningSensor, date] in
            var takenAt = Date.distantPast
            for await reading in runningSensor.readings(pod) where date.now.timeIntervalSince(takenAt) >= Self.strideInterval {
                takenAt = date.now
                self.lastStride = reading
                self.liveActivity?.noteChange()
            }
        })
    }

    func stopListeningToSensors() {
        for task in sensorTasks { task.cancel() }
        sensorTasks = []
        (lastHeartRate, lastStride) = (nil, RunningSensorReading())
    }
}
