import Foundation

/// Keyless catalog used when Google Books refuses requests because its quota is exhausted.
struct OpenLibraryService {
    enum ServiceError: LocalizedError {
        case invalidQuery
        case invalidResponse
        case requestFailed(statusCode: Int)

        var errorDescription: String? {
            switch self {
            case .invalidQuery:
                "Enter a title, author, ISBN, or subject to search for."
            case .invalidResponse:
                "Open Library returned an invalid response."
            case .requestFailed(let statusCode):
                "Open Library could not complete the request (HTTP \(statusCode))."
            }
        }
    }

    private static let fields = [
        "key", "title", "author_name", "cover_i", "first_publish_year", "publisher",
        "number_of_pages_median", "subject", "isbn", "ratings_average", "ratings_count"
    ].joined(separator: ",")

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func search(for query: String, maxResults: Int = 20) async throws -> [Book] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { throw ServiceError.invalidQuery }
        return try await fetch([URLQueryItem(name: "q", value: query)], maxResults: maxResults)
    }

    func books(inSubject subject: String, maxResults: Int = 20) async throws -> [Book] {
        let subject = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !subject.isEmpty else { throw ServiceError.invalidQuery }
        return try await fetch([URLQueryItem(name: "subject", value: subject)], maxResults: maxResults)
    }

    private func fetch(_ queryItems: [URLQueryItem], maxResults: Int) async throws -> [Book] {
        var components = URLComponents(string: "https://openlibrary.org/search.json")
        components?.queryItems = queryItems + [
            URLQueryItem(name: "limit", value: String(min(max(1, maxResults), 40))),
            URLQueryItem(name: "fields", value: Self.fields)
        ]
        guard let url = components?.url else { throw ServiceError.invalidQuery }

        let (data, response) = try await session.data(from: url)
        guard let response = response as? HTTPURLResponse else {
            throw ServiceError.invalidResponse
        }
        guard (200...299).contains(response.statusCode) else {
            throw ServiceError.requestFailed(statusCode: response.statusCode)
        }

        do {
            return try JSONDecoder().decode(SearchResponse.self, from: data).docs.compactMap(\.book)
        } catch {
            throw ServiceError.invalidResponse
        }
    }
}

private struct SearchResponse: Decodable {
    let docs: [Document]
}

private struct Document: Decodable {
    let key: String?
    let title: String?
    let author_name: [String]?
    let cover_i: Int?
    let first_publish_year: Int?
    let publisher: [String]?
    let number_of_pages_median: Int?
    let subject: [String]?
    let isbn: [String]?
    let ratings_average: Double?
    let ratings_count: Int?

    var book: Book? {
        guard let key, let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
            return nil
        }
        let workURL = URL(string: "https://openlibrary.org\(key)")
        return Book(
            id: "openlibrary:\(key)",
            title: title,
            authors: author_name ?? [],
            publisher: publisher?.first,
            publishedDate: first_publish_year.map(String.init),
            pageCount: number_of_pages_median,
            categories: Array((subject ?? []).prefix(4)),
            averageRating: ratings_average,
            ratingsCount: ratings_count,
            thumbnailURL: cover_i.flatMap { URL(string: "https://covers.openlibrary.org/b/id/\($0)-L.jpg") },
            informationURL: workURL,
            isbn13: isbn?.first(where: { $0.count == 13 })
        )
    }
}
