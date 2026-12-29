import FouleeDomain
import Foundation

/// What a sensor paired with the iPhone measures during the outing (#1222).
extension ActiveSessionStore {
    /// The heart rate, while a sensor states one: `nil` without a sensor, and
    /// once its last reading is too old to be the wearer's.
    var heartRate: Int? { lastHeartRate?.bpm(at: date.now) }

    /// Listens until the outing is over, its pauses included: a heart goes on
    /// beating at a red light.
    func listenToSensors(since start: Date) {
        stopListeningToSensors()
        sensorTask = Task { [liveHeartRate] in
            for await reading in liveHeartRate.readings(start) {
                self.lastHeartRate = reading
                self.liveActivity?.noteChange()
            }
        }
    }

    func stopListeningToSensors() {
        sensorTask?.cancel()
        sensorTask = nil
        lastHeartRate = nil
    }
}
