import Dependencies
import FouleeDomain
import Foundation
import Observation

/// The routines prepared on the iPhone (#883), kept on it and sent to the
/// watch with the rest of the context.
///
/// In `UserDefaults.standard`: no other process reads them (#871). Until the
/// person changes anything, the examples are offered, dated so that any
/// change made on the iPhone wins.
@Observable
final class RoutineStore {
    private(set) var routines: [Routine]
    @ObservationIgnored @Dependency(\.date) private var date
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let publish: (RoutineBook) -> Void

    init(
        defaults: UserDefaults = .standard,
        publish: @escaping (RoutineBook) -> Void = { PhoneWatchSync.shared.publish(routines: $0) }
    ) {
        self.defaults = defaults
        self.publish = publish
        routines = Self.stored(in: defaults).routines
    }

    /// What the iPhone keeps, or the examples before any change.
    nonisolated static func stored(in defaults: UserDefaults = .standard) -> RoutineBook {
        RoutineBookPreference.read(from: defaults) ?? .examples(at: .distantPast)
    }

    func save(_ routine: Routine) {
        if let index = routines.firstIndex(where: { $0.id == routine.id }) {
            routines[index] = routine
        } else {
            routines.append(routine)
        }
        commit()
    }

    func delete(at offsets: IndexSet) {
        routines.remove(atOffsets: offsets)
        commit()
    }

    func move(from offsets: IndexSet, to destination: Int) {
        routines.move(fromOffsets: offsets, toOffset: destination)
        commit()
    }

    private func commit() {
        let book = RoutineBook(updatedAt: date.now, routines: routines)
        RoutineBookPreference.write(book, to: defaults)
        publish(book)
    }
}
