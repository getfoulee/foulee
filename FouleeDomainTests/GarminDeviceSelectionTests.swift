import Foundation
import Testing
@testable import FouleeDomain

@Suite("Garmin device selection")
struct GarminDeviceSelectionTests {
    private static let asked = Date(timeIntervalSince1970: 1_760_961_600)

    @Test("An answer is taken only within the window after « Choisir ma montre »")
    func answerWindow() {
        let window = GarminDeviceSelection.answerWindow
        #expect(GarminDeviceSelection.acceptsAnswer(requestedAt: Self.asked, now: Self.asked))
        #expect(GarminDeviceSelection.acceptsAnswer(requestedAt: Self.asked, now: Self.asked.addingTimeInterval(window)))
        #expect(!GarminDeviceSelection.acceptsAnswer(requestedAt: Self.asked, now: Self.asked.addingTimeInterval(window + 1)))
        #expect(!GarminDeviceSelection.acceptsAnswer(requestedAt: Self.asked, now: Self.asked.addingTimeInterval(-1)))
    }

    @Test("Without a request, no answer is taken")
    func noRequest() {
        #expect(!GarminDeviceSelection.acceptsAnswer(requestedAt: nil, now: Self.asked))
    }

    @Test("A watch name is cut to the longest one can have")
    func boundedName() {
        let longest = String(repeating: "a", count: GarminDeviceSelection.maximumNameLength)
        #expect(GarminDeviceSelection.boundedName("Ma Forerunner") == "Ma Forerunner")
        #expect(GarminDeviceSelection.boundedName(longest + "bcd") == longest)
    }
}
