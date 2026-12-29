@preconcurrency import CoreBluetooth
import FouleeDomain
import Foundation

extension RunningSensorClient {
    nonisolated static let liveValue = RunningSensorClient(
        search: {
            AsyncStream { continuation in
                let search = Task { @MainActor in RunningSensorSearch(continuation) }
                continuation.onTermination = { _ in Task { await search.value.stop() } }
            }
        },
        readings: { sensor in
            AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
                let link = Task { @MainActor in RunningSensorLink(to: sensor.id, continuation) }
                continuation.onTermination = { _ in Task { await link.value.stop() } }
            }
        }
    )
}

/// The Bluetooth SIG's identifiers for a foot pod.
private enum FootPod {
    static let speedAndCadence = CBUUID(string: "1814")
    static let movement = CBUUID(string: "2A53")
    /// A pod that states a power does it as a bike's power meter does.
    static let cyclingPower = CBUUID(string: "1818")
    static let power = CBUUID(string: "2A63")
}

/// Lists the foot pods around. The manager calls back on the main queue,
/// where this lives.
private final class RunningSensorSearch: NSObject, @MainActor CBCentralManagerDelegate {
    private let continuation: AsyncStream<RunningSensorClient.Search>.Continuation
    private var manager: CBCentralManager?
    private var found: [RunningSensor] = []

    init(_ continuation: AsyncStream<RunningSensorClient.Search>.Continuation) {
        self.continuation = continuation
        super.init()
        manager = CBCentralManager(delegate: self, queue: .main, options: [CBCentralManagerOptionShowPowerAlertKey: false])
    }

    func stop() {
        if manager?.state == .poweredOn { manager?.stopScan() }
        manager = nil
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            continuation.yield(.found(found))
            central.scanForPeripherals(withServices: [FootPod.speedAndCadence])
        case .unauthorized, .unsupported: continuation.yield(.refused)
        case .poweredOff: continuation.yield(.off)
        default: break
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi: NSNumber
    ) {
        guard found.count < RunningSensorStore.longestList,
              !found.contains(where: { $0.id == peripheral.identifier }) else { return }
        let name = peripheral.name?.prefix(RunningSensorStore.longestName).trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        found.append(RunningSensor(
            id: peripheral.identifier,
            name: name.isEmpty ? String(localized: "Capteur de foulée") : name
        ))
        continuation.yield(.found(found))
    }
}

/// Stays connected to one foot pod and reads what it notifies.
private final class RunningSensorLink: NSObject, @MainActor CBCentralManagerDelegate, @MainActor CBPeripheralDelegate {
    private let sensorID: UUID
    private let continuation: AsyncStream<RunningSensorReading>.Continuation
    private var manager: CBCentralManager?
    /// CoreBluetooth holds no peripheral: released, its connection drops.
    private var pod: CBPeripheral?
    private var reading = RunningSensorReading()

    init(to sensorID: UUID, _ continuation: AsyncStream<RunningSensorReading>.Continuation) {
        self.sensorID = sensorID
        self.continuation = continuation
        super.init()
        manager = CBCentralManager(delegate: self, queue: .main, options: [CBCentralManagerOptionShowPowerAlertKey: false])
    }

    func stop() {
        if let pod, manager?.state == .poweredOn { manager?.cancelPeripheralConnection(pod) }
        (manager, pod) = (nil, nil)
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central.state == .poweredOn,
              let known = central.retrievePeripherals(withIdentifiers: [sensorID]).first else { return }
        known.delegate = self
        pod = known
        // Never times out: the pod may wake up with the first strides.
        central.connect(known)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([FootPod.speedAndCadence, FootPod.cyclingPower])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: (any Error)?) {
        guard peripheral === pod else { return }
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: (any Error)?) {
        guard peripheral === pod else { return }
        central.connect(peripheral)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics([FootPod.movement, FootPod.power], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: (any Error)?) {
        for characteristic in service.characteristics ?? [] { peripheral.setNotifyValue(true, for: characteristic) }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: (any Error)?) {
        guard let message = characteristic.value else { return }
        let taken = switch characteristic.uuid {
        case FootPod.movement: reading.take(movement: message, at: .now)
        case FootPod.power: reading.take(power: message, at: .now)
        default: false
        }
        if taken { continuation.yield(reading) }
    }
}
