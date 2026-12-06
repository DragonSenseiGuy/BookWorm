import Foundation
import Observation

@MainActor
@Observable
final class CatalogStore {
    enum Request {
        case home
        case search(String)
        case genre(String)
    }

    private(set) var books: [Book] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var sectionTitle = "Trending Books"

    private let service: GoogleBooksService
    private let fallbackService = OpenLibraryService()
    private var currentRequest: Request = .home
    private var requestTask: Task<[Book], Error>?
    private var requestID = UUID()

    init(service: GoogleBooksService? = nil) {
        let configuredKey = Bundle.main.object(forInfoDictionaryKey: "GoogleBooksAPIKey") as? String
        self.service = service ?? GoogleBooksService(apiKey: configuredKey)
    }

    func loadHome() async {
        await load(.home)
    }

    func search(for query: String) async {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            await loadHome()
            return
        }
        await load(.search(query))
    }

    func loadGenre(_ genre: String) async {
        await load(.genre(genre))
    }

    func refresh() async {
        await load(currentRequest)
    }

    func cancelRequest() {
        requestTask?.cancel()
        requestTask = nil
        isLoading = false
    }

    private func load(_ request: Request) async {
        requestTask?.cancel()

        let id = UUID()
        requestID = id
        currentRequest = request
        sectionTitle = title(for: request)
        errorMessage = nil
        isLoading = true

        #if DEBUG
        if UICapture.isActive {
            books = UICapture.catalog(for: request)
            isLoading = false
            return
        }
        #endif

        let task = Task { [service, fallbackService] in
            do {
                switch request {
                case .home:
                    return try await service.homeBooks()
                case .search(let query):
                    return try await service.search(for: query)
                case .genre(let genre):
                    return try await service.books(inSubject: genre)
                }
            } catch GoogleBooksService.ServiceError.rateLimited {
                switch request {
                case .home:
                    return try await fallbackService.books(inSubject: "Fiction")
                case .search(let query):
                    return try await fallbackService.search(for: query)
                case .genre(let genre):
                    return try await fallbackService.books(inSubject: genre)
                }
            }
        }
        requestTask = task

        do {
            let results = try await task.value
            guard requestID == id else { return }
            books = results
        } catch is CancellationError {
            return
        } catch {
            guard requestID == id else { return }
            errorMessage = message(for: error)
        }

        guard requestID == id else { return }
        requestTask = nil
        isLoading = false
    }

    private func title(for request: Request) -> String {
        switch request {
        case .home:
            "Trending Books"
        case .search(let query):
            "Results for “\(query)”"
        case .genre(let genre):
            "\(genre) Books"
        }
    }

    private func message(for error: Error) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost:
                return "You appear to be offline. Check your connection and try again."
            case .timedOut:
                return "The request took too long. Please try again."
            default:
                break
            }
        }

        return (error as? LocalizedError)?.errorDescription
            ?? "Books could not be loaded. Please try again."
    }
}
