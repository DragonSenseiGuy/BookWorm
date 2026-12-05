import SwiftUI

// MARK: - Data Models

struct Book: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let authors: [String]
    let description: String?
    let publisher: String?
    let publishedDate: String?
    let pageCount: Int?
    let categories: [String]
    let averageRating: Double?
    let ratingsCount: Int?
    let thumbnailURL: URL?
    let previewURL: URL?
    let informationURL: URL?
    let isbn13: String?

    init(
        id: String,
        title: String,
        authors: [String] = [],
        description: String? = nil,
        publisher: String? = nil,
        publishedDate: String? = nil,
        pageCount: Int? = nil,
        categories: [String] = [],
        averageRating: Double? = nil,
        ratingsCount: Int? = nil,
        thumbnailURL: URL? = nil,
        previewURL: URL? = nil,
        informationURL: URL? = nil,
        isbn13: String? = nil
    ) {
        self.id = id
        self.title = title
        self.authors = authors
        self.description = description
        self.publisher = publisher
        self.publishedDate = publishedDate
        self.pageCount = pageCount
        self.categories = categories
        self.averageRating = averageRating
        self.ratingsCount = ratingsCount
        self.thumbnailURL = thumbnailURL
        self.previewURL = previewURL
        self.informationURL = informationURL
        self.isbn13 = isbn13
    }

    var authorText: String {
        authors.isEmpty ? "Unknown author" : authors.joined(separator: ", ")
    }

    // Intentional fallback artwork for books without a usable remote cover.
    var coverColors: [Color] {
        let palettes: [[Color]] = [
            [Color(red: 0.13, green: 0.11, blue: 0.14), Color(red: 0.25, green: 0.22, blue: 0.27)],
            [Color(red: 0.12, green: 0.25, blue: 0.55), Color(red: 0.05, green: 0.10, blue: 0.28)],
            [Color(red: 0.10, green: 0.25, blue: 0.21), Color(red: 0.04, green: 0.13, blue: 0.12)],
            [Color(red: 0.65, green: 0.35, blue: 0.11), Color(red: 0.33, green: 0.16, blue: 0.06)],
            [Color(red: 0.12, green: 0.20, blue: 0.34), Color(red: 0.05, green: 0.09, blue: 0.18)],
            [Color(red: 0.48, green: 0.16, blue: 0.32), Color(red: 0.22, green: 0.06, blue: 0.15)]
        ]

        var hash: UInt64 = 14695981039346656037
        for byte in title.utf8 {
            hash = (hash ^ UInt64(byte)) &* 1099511628211
        }
        return palettes[Int(hash % UInt64(palettes.count))]
    }

    var coverSymbol: String { "book.closed.fill" }
}

struct Reel: Identifiable {
    let id: String
    let format: String
    let title: String
    let author: String
    let tagline: String
    let videoFilename: String
}

struct Genre: Identifiable {
    let id = UUID()
    let name: String
    let symbol: String
    let tint: Color
}

// MARK: - Curated App Content

enum AppContent {
    static let reels: [Reel] = [
        Reel(id: "life-experiment-trailer", format: "Trailer", title: "The Life Experiment", author: "Jess Kitching",
             tagline: "Two lost strangers. One life-changing decision.",
             videoFilename: "life-experiment-trailer.mp4"),
        Reel(id: "life-experiment-review", format: "Book Review", title: "The Life Experiment", author: "Jess Kitching",
             tagline: "‘Heartwarming and uplifting’ — Rachael Johns",
             videoFilename: "life-experiment-review.mp4"),
        Reel(id: "life-experiment-reader", format: "Reader Story", title: "The Life Experiment", author: "Jess Kitching",
             tagline: "‘A story you’ll never forget’ — Sophie",
             videoFilename: "life-experiment-reader.mp4"),
    ]

    static let genres: [Genre] = [
        Genre(name: "Fantasy", symbol: "wand.and.stars", tint: Color(red: 0.55, green: 0.35, blue: 0.85)),
        Genre(name: "Mystery", symbol: "questionmark.circle.fill", tint: Color(red: 0.2, green: 0.5, blue: 0.6)),
        Genre(name: "Romance", symbol: "heart.fill", tint: Color(red: 0.9, green: 0.35, blue: 0.5)),
        Genre(name: "Sci-Fi", symbol: "atom", tint: Color(red: 0.25, green: 0.6, blue: 0.85)),
        Genre(name: "Adventure", symbol: "map.fill", tint: Color(red: 0.9, green: 0.55, blue: 0.2)),
        Genre(name: "Horror", symbol: "moon.stars.fill", tint: Color(red: 0.4, green: 0.3, blue: 0.5)),
    ]
}
