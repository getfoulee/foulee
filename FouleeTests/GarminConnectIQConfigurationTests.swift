import FouleeDomain
import Foundation
import Testing
@testable import Foulee

@Suite("Garmin Connect IQ configuration")
struct GarminConnectIQConfigurationTests {
    @Test("Only the Garmin return scheme is routed to the SDK parser")
    func deviceSelectionResponseRouting() throws {
        let returnURL = try #require(URL(string: "foulee-ciq://device-selection?devices=abc"))
        #expect(GarminConnectIQConfiguration.isDeviceSelectionResponse(returnURL))

        // The widget deep links share a prefix — they must never reach the SDK.
        let deepLink = try #require(URL(string: "foulee://hydration"))
        #expect(!GarminConnectIQConfiguration.isDeviceSelectionResponse(deepLink))

        let foreign = try #require(URL(string: "https://example.com"))
        #expect(!GarminConnectIQConfiguration.isDeviceSelectionResponse(foreign))
    }

    @Test("Scheme matching ignores case, as iOS does")
    func schemeCaseInsensitivity() throws {
        let shouted = try #require(URL(string: "FOULEE-CIQ://device-selection"))
        #expect(GarminConnectIQConfiguration.isDeviceSelectionResponse(shouted))
    }

    // A literal that fails to parse would drop out of `watchApps` silently,
    // and the phone would stop hearing that watch app.
    @Test("The production and beta watch apps both parse, each with its own store entry")
    func watchApps() throws {
        let production = try GarminWatchApp(
            id: #require(GarminConnectIQConfiguration.productionApplicationUUID),
            storeID: #require(GarminConnectIQConfiguration.productionStoreUUID)
        )
        let beta = try GarminWatchApp(
            id: #require(GarminConnectIQConfiguration.betaApplicationUUID),
            storeID: #require(GarminConnectIQConfiguration.betaStoreUUID)
        )
        #expect(Set([production.id, production.storeID, beta.id, beta.storeID]).count == 4)
        #expect(GarminConnectIQConfiguration.watchApps == [production, beta])
    }
}

@Suite("Garmin device store")
struct GarminDeviceStoreTests {
    @Test("Authorized devices survive a relaunch")
    func roundTrip() throws {
        let defaults = try #require(UserDefaults(suiteName: "garmin.device.store.tests"))
        defaults.removePersistentDomain(forName: "garmin.device.store.tests")

        #expect(GarminDeviceStore.read(from: defaults).isEmpty)
        let devices = [
            GarminDevice(id: UUID(), modelName: "Forerunner 965", friendlyName: "Ma Forerunner"),
            GarminDevice(id: UUID(), modelName: "fenix 8", friendlyName: "La fēnix")
        ]
        GarminDeviceStore.write(devices, to: defaults)
        #expect(GarminDeviceStore.read(from: defaults) == devices)

        defaults.removePersistentDomain(forName: "garmin.device.store.tests")
    }

    @Test("Garbage in the store reads back as no devices, never as a crash")
    func corruptedStore() throws {
        let defaults = try #require(UserDefaults(suiteName: "garmin.device.store.corrupt.tests"))
        defaults.removePersistentDomain(forName: "garmin.device.store.corrupt.tests")

        defaults.set(Data("pas du JSON".utf8), forKey: "garmin.connectiq.devices")
        #expect(GarminDeviceStore.read(from: defaults).isEmpty)

        defaults.removePersistentDomain(forName: "garmin.device.store.corrupt.tests")
    }
}
