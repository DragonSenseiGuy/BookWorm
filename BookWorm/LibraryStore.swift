import Foundation
import Observation

struct ReadingActivity: Codable, Identifiable {
    var id: String { book.id }
    var book: Book
    var progress: Double
    var lastViewedAt: Date
}

struct ReaderPosition: Codable, Equatable {
    var chapter: Int
    var paragraph: Int
}

@MainActor
@Observable
final class LibraryStore {
    private struct StoredLibrary: Codable {
        var savedBooks: [Book]
        var activities: [ReadingActivity]
        var readerPositions: [String: ReaderPosition]?
    }

    private(set) var savedBooks: [Book] = []
    private(set) var activities: [ReadingActivity] = []
    private var readerPositions: [String: ReaderPosition] = [:]

    private let defaults: UserDefaults
    private let storageKey = "bookworm.local-library.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        restore()
    }

    var continueReading: [ReadingActivity] {
        activities.filter { $0.progress > 0 && $0.progress < 1 }
    }

    var recentlyViewed: [ReadingActivity] {
        activities
    }

    func isSaved(_ book: Book) -> Bool {
        savedBooks.contains { $0.id == book.id }
    }

    func toggleSaved(_ book: Book) {
        if let index = savedBooks.firstIndex(where: { $0.id == book.id }) {
            savedBooks.remove(at: index)
        } else {
            savedBooks.insert(book, at: 0)
        }
        persist()
    }

    func recordViewed(_ book: Book) {
        if let index = activities.firstIndex(where: { $0.book.id == book.id }) {
            var activity = activities.remove(at: index)
            activity.book = book
            activity.lastViewedAt = .now
            activities.insert(activity, at: 0)
        } else {
            activities.insert(
                ReadingActivity(book: book, progress: 0, lastViewedAt: .now),
                at: 0
            )
        }
        activities = Array(activities.prefix(20))
        persist()
    }

    func progress(for book: Book) -> Double {
        activities.first { $0.book.id == book.id }?.progress ?? 0
    }

    func setProgress(_ progress: Double, for book: Book) {
        let progress = min(max(progress, 0), 1)
        if let index = activities.firstIndex(where: { $0.book.id == book.id }) {
            activities[index].book = book
            activities[index].progress = progress
            activities[index].lastViewedAt = .now
            activities.sort { $0.lastViewedAt > $1.lastViewedAt }
        } else {
            activities.insert(
                ReadingActivity(book: book, progress: progress, lastViewedAt: .now),
                at: 0
            )
        }
        persist()
    }

    /// The same Gutenberg text shares one bookmark, whichever catalog entry opened it.
    private func readerKey(for book: Book) -> String {
        book.gutenbergID.map { "gutenberg-\($0)" } ?? book.id
    }

    func readerPosition(for book: Book) -> ReaderPosition? {
        readerPositions[readerKey(for: book)] ?? readerPositions[book.id]
    }

    func setReaderPosition(_ position: ReaderPosition, for book: Book) {
        let key = readerKey(for: book)
        guard readerPositions[key] != position else { return }
        readerPositions[key] = position
        persist()
    }

    private func restore() {
        guard
            let data = defaults.data(forKey: storageKey),
            let stored = try? JSONDecoder().decode(StoredLibrary.self, from: data)
        else { return }

        savedBooks = stored.savedBooks
        activities = stored.activities.sorted { $0.lastViewedAt > $1.lastViewedAt }
        readerPositions = stored.readerPositions ?? [:]
    }

    private func persist() {
        let stored = StoredLibrary(
            savedBooks: savedBooks,
            activities: activities,
            readerPositions: readerPositions
        )
        guard let data = try? JSONEncoder().encode(stored) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
