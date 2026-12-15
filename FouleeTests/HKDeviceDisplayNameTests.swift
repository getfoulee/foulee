import FouleeHealth
import HealthKit
import Testing

@Suite("Heart-rate device name")
struct HKDeviceDisplayNameTests {
    private func device(name: String?, manufacturer: String? = nil, model: String? = nil) -> HKDevice {
        HKDevice(
            name: name,
            manufacturer: manufacturer,
            model: model,
            hardwareVersion: nil,
            firmwareVersion: nil,
            softwareVersion: nil,
            localIdentifier: nil,
            udiDeviceIdentifier: nil
        )
    }

    @Test("Santé's name comes first")
    func name() {
        #expect(device(name: "COROS HRM", manufacturer: "COROS", model: "HRM").displayName == "COROS HRM")
    }

    @Test("Without a name, the maker and the model")
    func makerAndModel() {
        #expect(device(name: nil, manufacturer: "Polar", model: "H10").displayName == "Polar H10")
        #expect(device(name: " ", manufacturer: "Wahoo", model: nil).displayName == "Wahoo")
    }

    @Test("Nothing to name, nothing said")
    func nothing() {
        #expect(device(name: nil, manufacturer: " ", model: "").displayName == nil)
    }
}
