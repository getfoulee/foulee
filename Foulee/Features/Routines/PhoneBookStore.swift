import Dependencies
import FouleeDomain
import Foundation
import Observation

/// A list the iPhone prepares for the watch — the routines (#883), the gyms
/// (#983) — kept on it and sent with the rest of the context.
///
/// In `UserDefaults.standard`: no other process reads them (#871). Until the
/// person changes anything, `fallback` is offered, dated so that any change
/// made on the iPhone wins.
@Observable
final class PhoneBookStore<Book: WatchItemBook> {
    private(set) var items: [Book.Item]
    @ObservationIgnored @Dependency(\.date) private var date
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let publish: (Book) -> Void

    init(defaults: UserDefaults, fallback: Book, publish: @escaping (Book) -> Void) {
        self.defaults = defaults
        self.publish = publish
        items = (WatchBookStore<Book>.read(from: defaults) ?? fallback).items
    }

    func save(_ item: Book.Item) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index] = item
        } else {
            items.append(item)
        }
        commit()
    }

    func delete(at offsets: IndexSet) {
        items.remove(atOffsets: offsets)
        commit()
    }

    func move(from offsets: IndexSet, to destination: Int) {
        items.move(fromOffsets: offsets, toOffset: destination)
        commit()
    }

    private func commit() {
        let book = Book(updatedAt: date.now, items: items)
        WatchBookStore<Book>.write(book, to: defaults)
        publish(book)
    }
}

/// The routines prepared on the iPhone (#883); the examples until the person
/// changes anything.
typealias RoutineStore = PhoneBookStore<RoutineBook>

extension PhoneBookStore where Book == RoutineBook {
    convenience init(
        defaults: UserDefaults = .standard,
        publish: @escaping (RoutineBook) -> Void = { PhoneWatchSync.shared.publish(routines: $0) }
    ) {
        self.init(defaults: defaults, fallback: .examples(at: .distantPast), publish: publish)
    }

    var routines: [Routine] {
        items
    }

    /// What the iPhone keeps, or the examples before any change.
    nonisolated static func stored(in defaults: UserDefaults = .standard) -> RoutineBook {
        RoutineBookPreference.read(from: defaults) ?? .examples(at: .distantPast)
    }
}

/// The gyms and the empty weight of their machines (#983); none at first.
typealias GymStore = PhoneBookStore<GymBook>

extension PhoneBookStore where Book == GymBook {
    convenience init(
        defaults: UserDefaults = .standard,
        publish: @escaping (GymBook) -> Void = { PhoneWatchSync.shared.publish(gyms: $0) }
    ) {
        self.init(defaults: defaults, fallback: GymBook(updatedAt: .distantPast, gyms: []), publish: publish)
    }
}
