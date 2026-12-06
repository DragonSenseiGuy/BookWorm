import Foundation

struct GoogleBooksService {
    enum Order: String {
        case relevance
        case newest
    }

    enum ServiceError: LocalizedError {
        case invalidQuery
        case invalidResponse
        case requestFailed(statusCode: Int)
        case rateLimited
        case serviceUnavailable

        var errorDescription: String? {
            switch self {
            case .invalidQuery:
                "Enter a title, author, ISBN, or subject to search for."
            case .invalidResponse:
                "Google Books returned an invalid response."
            case .requestFailed(let statusCode):
                "Google Books could not complete the request (HTTP \(statusCode))."
            case .rateLimited:
                "Google Books is receiving too many requests right now. Please try again later."
            case .serviceUnavailable:
                "The book service is temporarily busy. Please try again."
            }
        }
    }

    private let session: URLSession
    private let apiKey: String?
    private let bundleIdentifier: String?
    private let maximumAttempts = 5

    init(
        session: URLSession = .shared,
        apiKey: String? = nil,
        bundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) {
        self.session = session
        self.apiKey = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.bundleIdentifier = bundleIdentifier
    }

    func search(
        for query: String,
        orderBy: Order = .relevance,
        startIndex: Int = 0,
        maxResults: Int = 20
    ) async throws -> [Book] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { throw ServiceError.invalidQuery }

        var components = URLComponents(string: "https://www.googleapis.com/books/v1/volumes")
        var queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "orderBy", value: orderBy.rawValue),
            URLQueryItem(name: "printType", value: "books"),
            URLQueryItem(name: "startIndex", value: String(max(0, startIndex))),
            URLQueryItem(name: "maxResults", value: String(min(max(1, maxResults), 40))),
            URLQueryItem(name: "prettyPrint", value: "false")
        ]

        if let apiKey, !apiKey.isEmpty {
            queryItems.append(URLQueryItem(name: "key", value: apiKey))
        }

        components?.queryItems = queryItems
        guard let url = components?.url else { throw ServiceError.invalidQuery }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        if let apiKey, !apiKey.isEmpty, let bundleIdentifier, !bundleIdentifier.isEmpty {
            request.setValue(bundleIdentifier, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        }

        var attempt = 1
        while true {
            let (data, response) = try await session.data(for: request)
            guard let response = response as? HTTPURLResponse else {
                throw ServiceError.invalidResponse
            }

            if (200...299).contains(response.statusCode) {
                do {
                    let result = try JSONDecoder().decode(VolumesResponse.self, from: data)
                    return (result.items ?? []).compactMap { $0.value?.book }
                } catch {
                    throw ServiceError.invalidResponse
                }
            }

            if response.statusCode == 429 {
                throw ServiceError.rateLimited
            }

            guard response.statusCode == 503 else {
                throw ServiceError.requestFailed(statusCode: response.statusCode)
            }

            guard attempt < maximumAttempts else {
                throw ServiceError.serviceUnavailable
            }

            let retryAfter = response.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init)
            let backoff = 0.5 * pow(2, Double(attempt - 1))
            let delay = min(retryAfter ?? backoff * Double.random(in: 0.8...1.2), 5)
            try await Task.sleep(for: .seconds(delay))
            attempt += 1
        }
    }

    func books(
        inSubject subject: String,
        orderBy: Order = .relevance,
        maxResults: Int = 20
    ) async throws -> [Book] {
        let subject = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !subject.isEmpty else { throw ServiceError.invalidQuery }
        return try await search(
            for: "subject:\"\(subject)\"",
            orderBy: orderBy,
            maxResults: maxResults
        )
    }

    func homeBooks() async throws -> [Book] {
        try await books(inSubject: "Juvenile Fiction")
    }
}

private struct VolumesResponse: Decodable {
    let items: [LossyVolume]?
}

private struct LossyVolume: Decodable {
    let value: Volume?

    init(from decoder: Decoder) throws {
        value = try? Volume(from: decoder)
    }
}

private struct Volume: Decodable {
    let id: String
    let volumeInfo: VolumeInfo?

    var book: Book {
        let title = volumeInfo?.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayTitle = title.flatMap { $0.isEmpty ? nil : $0 } ?? "Untitled Book"
        return Book(
            id: id,
            title: displayTitle,
            authors: volumeInfo?.authors ?? [],
            description: volumeInfo?.description,
            publisher: volumeInfo?.publisher,
            publishedDate: volumeInfo?.publishedDate,
            pageCount: volumeInfo?.pageCount,
            categories: volumeInfo?.categories ?? [],
            averageRating: volumeInfo?.averageRating,
            ratingsCount: volumeInfo?.ratingsCount,
            thumbnailURL: volumeInfo?.imageLinks?.bestImageURL,
            previewURL: volumeInfo?.previewLink.flatMap(URL.init(string:)),
            informationURL: volumeInfo?.infoLink.flatMap(URL.init(string:)),
            isbn13: volumeInfo?.industryIdentifiers?.first(where: { $0.type == "ISBN_13" })?.identifier,
            language: volumeInfo?.language
        )
    }
}

private struct VolumeInfo: Decodable {
    let title: String?
    let authors: [String]?
    let description: String?
    let publisher: String?
    let publishedDate: String?
    let pageCount: Int?
    let categories: [String]?
    let averageRating: Double?
    let ratingsCount: Int?
    let imageLinks: ImageLinks?
    let previewLink: String?
    let infoLink: String?
    let industryIdentifiers: [IndustryIdentifier]?
    let language: String?
}

private struct ImageLinks: Decodable {
    let thumbnail: String?
    let smallThumbnail: String?

    var bestImageURL: URL? {
        (thumbnail ?? smallThumbnail).flatMap { value in
            guard var components = URLComponents(string: value) else { return nil }
            components.scheme = "https"
            return components.url
        }
    }
}

private struct IndustryIdentifier: Decodable {
    let type: String
    let identifier: String
}
