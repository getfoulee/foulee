import Dependencies
import FouleeDomain
import Foundation

/// A foot pod chosen in Réglages › Capteurs (#1223). The identifier is this
/// iPhone's own for it: neither the name nor it leaves the iPhone.
nonisolated struct RunningSensor: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    var name: String
}

/// The foot pods over Bluetooth: iOS reads a heart-rate strap by itself
/// (`LiveHeartRateClient`), not these.
///
/// Bluetooth is only touched, and its permission only asked, once the wearer
/// looks for a sensor or has chosen one.
nonisolated struct RunningSensorClient: Sendable {
    enum Search: Equatable, Sendable {
        /// Those around, in the order they were heard.
        case found([RunningSensor])
        /// Bluetooth refused to Foulée.
        case refused
        /// Bluetooth turned off.
        case off
    }

    /// The one chosen in Réglages; `nil` when there is none.
    var chosen: @Sendable () -> RunningSensor? = { RunningSensorStore.read() }
    /// Looks for sensors until the stream is dropped.
    var search: @Sendable () -> AsyncStream<Search>
    /// What `sensor` measures, until the stream is dropped; it is connected
    /// to again whenever it comes back in range.
    var readings: @Sendable (_ sensor: RunningSensor) -> AsyncStream<RunningSensorReading>
}

nonisolated extension RunningSensorClient: DependencyKey {
    static let testValue = RunningSensorClient(
        chosen: { nil },
        search: { AsyncStream { $0.finish() } },
        readings: { _ in AsyncStream { $0.finish() } }
    )
    static let previewValue = RunningSensorClient(
        search: { AsyncStream { $0.yield(.found([RunningSensor(id: UUID(0), name: "Stryd")])) } },
        readings: { _ in AsyncStream { $0.finish() } }
    )
}

nonisolated extension DependencyValues {
    var runningSensor: RunningSensorClient {
        get { self[RunningSensorClient.self] }
        set { self[RunningSensorClient.self] = newValue }
    }
}

/// The chosen foot pod, on this iPhone only: another one would know it under
/// another identifier.
nonisolated enum RunningSensorStore {
    private static let key = "sensor.running"
    /// A name comes from the device: cut to what a row can show.
    static let longestName = 40
    /// At a race start, there are more of them than a page can help with.
    static let longestList = 20

    static func read(from defaults: UserDefaults = .standard) -> RunningSensor? {
        defaults.decoded(RunningSensor.self, forKey: key)
    }

    static func write(_ sensor: RunningSensor?, to defaults: UserDefaults = .standard) {
        guard let sensor else { return defaults.removeObject(forKey: key) }
        defaults.setEncoded(sensor, forKey: key)
    }
}
