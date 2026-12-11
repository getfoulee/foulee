import FouleeDomain
import Foundation
import Testing

/// Gyms and the empty weight of their bars and machines (#982).
@Suite("Gyms")
struct GymTests {
    private let legPress = StrengthExerciseID(rawValue: "leg-press")
    private let smithSquat = StrengthExerciseID(rawValue: "smith-machine-squat")
    private let date = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("A gym keeps an empty weight per exercise, within bounds")
    func emptyWeights() {
        var gym = Gym(name: "Salle du centre", emptyWeights: [legPress: 50])
        #expect(gym.emptyWeight(of: legPress) == 50)
        #expect(gym.emptyWeight(of: smithSquat) == nil)

        gym.setEmptyWeight(15, for: smithSquat)
        gym.setEmptyWeight(-5, for: legPress)
        #expect(gym.emptyWeight(of: legPress) == nil, "a weight of zero or less is none")
        gym.setEmptyWeight(9_000, for: legPress)
        #expect(gym.emptyWeight(of: legPress) == StrengthEntry.loadRange.upperBound)
        gym.setEmptyWeight(nil, for: legPress)
        #expect(gym.exercisesWithEmptyWeight == [smithSquat])
    }

    @Test("The exercises come in the catalogue's order, custom ones last")
    func order() {
        let custom = StrengthExerciseID(rawValue: "custom-1")
        let gym = Gym(name: "Maison", emptyWeights: [custom: 10, legPress: 50, StrengthExerciseID(rawValue: "squat"): 20])
        #expect(gym.exercisesWithEmptyWeight.map(\.rawValue) == ["squat", "leg-press", "custom-1"])
    }

    @Test("The book crosses to the watch, and a newer app's is refused")
    func transfer() throws {
        let book = GymBook(updatedAt: date, gyms: [Gym(name: "Salle du centre", emptyWeights: [legPress: 50])])
        #expect(GymBook.isTransfer(book.transferUserInfo))
        #expect(try #require(GymBook(transferUserInfo: book.transferUserInfo)) == book)
        #expect(GymBook(transferUserInfo: RoutineBook(updatedAt: date, routines: []).transferUserInfo) == nil)

        var newer = book
        newer.version = GymBook.currentVersion + 1
        #expect(GymBook(transferUserInfo: newer.transferUserInfo) == nil)
    }

    @Test("The watch keeps the newest book, whatever the order of delivery")
    func keepsNewest() {
        let store = Store()
        let older = GymBook(updatedAt: date, gyms: [])
        let newer = GymBook(updatedAt: date.addingTimeInterval(60), gyms: [Gym(name: "Maison")])
        #expect(GymBookPreference.keep(newer, in: store))
        #expect(!GymBookPreference.keep(older, in: store))
        #expect(GymBookPreference.read(from: store) == newer)
        #expect(newer.gym(newer.gyms[0].id)?.name == "Maison")
        #expect(newer.gym(nil) == nil)
    }

    @Test("The plates are what the total puts on top of the empty weight")
    func plates() {
        let gym = Gym(name: "Salle du centre", emptyWeights: [legPress: 50])
        #expect(gym.plates(of: legPress, inTotal: 90) == 40)
        #expect(gym.plates(of: legPress, inTotal: 30) == 0, "never fewer than no plate")
        #expect(gym.plates(of: smithSquat, inTotal: 90) == nil)
        #expect(gym.plates(of: legPress, inTotal: nil) == nil)
        #expect(gym.plates(of: nil, inTotal: 90) == nil)
    }

    @Test("The wrist keeps the gym chosen, while the book still has it")
    func chosenGym() {
        let store = Store()
        let gym = Gym(name: "Maison")
        let book = GymBook(updatedAt: date, gyms: [gym])
        #expect(GymPreference.read(from: store, in: book) == nil)
        GymPreference.write(gym.id, to: store)
        #expect(GymPreference.read(from: store, in: book) == gym)
        #expect(GymPreference.read(from: store, in: GymBook(updatedAt: date, gyms: [])) == nil, "a gym deleted on the iPhone")
        GymPreference.write(nil, to: store)
        #expect(GymPreference.read(from: store, in: book) == nil)
    }

    private final class Store: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values[key] = nil }
    }
}
