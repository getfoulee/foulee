import FouleeDomain
import Foundation
import Testing
@testable import Foulee

@Suite("Garmin device selection answer")
struct GarminDeviceSelectionAnswerTests {
    private static let asked = Date(timeIntervalSince1970: 1_760_961_600)
    private static let answer = URL(string: "foulee-ciq://device-select-resp?d=1")!
    private static let watch = GarminDevice(id: UUID(), modelName: "fr965", friendlyName: "Ma Forerunner")

    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let suiteName = "GarminDeviceSelectionAnswerTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try body(defaults)
    }

    @Test("A URL received without « Choisir ma montre » changes nothing")
    func unrequested() throws {
        try withDefaults { defaults in
            GarminDeviceStore.write([Self.watch], to: defaults)
            let forged = GarminDevice(id: UUID(), modelName: "x", friendlyName: "Fausse montre")
            let taken = GarminDeviceSelectionAnswer.accept(Self.answer, now: Self.asked, defaults: defaults) { _ in [forged] }
            #expect(taken.isEmpty)
            #expect(GarminDeviceStore.read(from: defaults) == [Self.watch])
        }
    }

    @Test("The answer to a request is taken once")
    func requestedOnce() throws {
        try withDefaults { defaults in
            GarminDeviceSelectionAnswer.markRequested(at: Self.asked, in: defaults)
            let now = Self.asked.addingTimeInterval(60)
            #expect(GarminDeviceSelectionAnswer.accept(Self.answer, now: now, defaults: defaults) { _ in [Self.watch] } == [Self.watch])
            #expect(GarminDeviceStore.read(from: defaults) == [Self.watch])

            let other = GarminDevice(id: UUID(), modelName: "x", friendlyName: "Autre")
            #expect(GarminDeviceSelectionAnswer.accept(Self.answer, now: now, defaults: defaults) { _ in [other] }.isEmpty)
            #expect(GarminDeviceStore.read(from: defaults) == [Self.watch])
        }
    }

    @Test("An answer after the window changes nothing")
    func expired() throws {
        try withDefaults { defaults in
            GarminDeviceSelectionAnswer.markRequested(at: Self.asked, in: defaults)
            let late = Self.asked.addingTimeInterval(GarminDeviceSelection.answerWindow + 1)
            #expect(GarminDeviceSelectionAnswer.accept(Self.answer, now: late, defaults: defaults) { _ in [Self.watch] }.isEmpty)
            #expect(GarminDeviceStore.read(from: defaults).isEmpty)
        }
    }

    @Test("At most eight watches are kept, with bounded names")
    func bounded() throws {
        try withDefaults { defaults in
            GarminDeviceSelectionAnswer.markRequested(at: Self.asked, in: defaults)
            let longName = String(repeating: "a", count: 10_000)
            let many = (0..<1_000).map { _ in GarminDevice(id: UUID(), modelName: longName, friendlyName: longName) }
            let taken = GarminDeviceSelectionAnswer.accept(Self.answer, now: Self.asked, defaults: defaults) { _ in many }
            #expect(taken.count == GarminDeviceSelection.maximumDevices)
            #expect(taken.allSatisfy { $0.friendlyName.count == GarminDeviceSelection.maximumNameLength })
            #expect(taken.allSatisfy { $0.modelName.count == GarminDeviceSelection.maximumNameLength })
        }
    }

    @Test("Cancelling in Garmin Connect keeps the watch already paired")
    func cancelled() throws {
        try withDefaults { defaults in
            GarminDeviceStore.write([Self.watch], to: defaults)
            GarminDeviceSelectionAnswer.markRequested(at: Self.asked, in: defaults)
            #expect(GarminDeviceSelectionAnswer.accept(Self.answer, now: Self.asked, defaults: defaults) { _ in [] }.isEmpty)
            #expect(GarminDeviceStore.read(from: defaults) == [Self.watch])
        }
    }
}
