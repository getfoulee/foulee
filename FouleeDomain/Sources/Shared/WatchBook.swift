import Foundation

/// A dated, versioned set of things the iPhone prepares and the watch
/// receives in the application context: the routines (#883), the gyms (#982).
///
/// Dated, so the watch keeps the newest whatever the order of delivery;
/// versioned, so a watch never reads a book a newer iPhone app wrote.
nonisolated public protocol WatchBook: Codable, Sendable {
    static var currentVersion: Int { get }
    /// The application context's key.
    static var transferKey: String { get }
    /// Where a device keeps the book.
    static var storageKey: String { get }

    var version: Int { get }
    var updatedAt: Date { get }
}

nonisolated public extension WatchBook {
    /// What the iPhone puts in the application context.
    var transferUserInfo: [String: Any] {
        guard let data = try? JSONEncoder().encode(self) else { return [:] }
        return [Self.transferKey: data]
    }

    /// The book a context carries; `nil` for any other context, and for one
    /// written by a newer iPhone app this watch cannot read right.
    init?(transferUserInfo userInfo: [String: Any]) {
        guard let data = userInfo[Self.transferKey] as? Data,
              let book = try? JSONDecoder().decode(Self.self, from: data),
              book.version <= Self.currentVersion else { return nil }
        self = book
    }

    /// Whether a context carries a book.
    static func isTransfer(_ userInfo: [String: Any]) -> Bool {
        userInfo[transferKey] != nil
    }
}

/// A book that is a list the iPhone edits: routines, gyms.
nonisolated public protocol WatchItemBook: WatchBook {
    associatedtype Item: Identifiable, Equatable, Sendable

    var items: [Item] { get }
    init(updatedAt: Date, items: [Item])
}

/// Where a device keeps a `WatchBook`.
nonisolated public enum WatchBookStore<Book: WatchBook> {
    /// What `store` keeps; `nil` before any.
    public static func read(from store: SettingsKeyValueStore) -> Book? {
        (store.object(forKey: Book.storageKey) as? Data).flatMap { try? JSONDecoder().decode(Book.self, from: $0) }
    }

    public static func write(_ book: Book, to store: SettingsKeyValueStore) {
        store.set(try? JSONEncoder().encode(book), forKey: Book.storageKey)
    }

    /// Keeps `book` unless `store` has a newer one; returns whether it did.
    @discardableResult
    public static func keep(_ book: Book, in store: SettingsKeyValueStore) -> Bool {
        if let kept = read(from: store), kept.updatedAt >= book.updatedAt { return false }
        write(book, to: store)
        return true
    }
}
