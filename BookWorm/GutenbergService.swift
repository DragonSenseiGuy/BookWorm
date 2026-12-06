import Foundation

/// Public-domain books from Project Gutenberg that can be read in full inside the app.
enum Gutenberg {
    static func book(id: Int, title: String, author: String, year: String) -> Book {
        Book(
            id: "gutenberg-\(id)",
            title: title,
            authors: [author],
            publisher: "Project Gutenberg",
            publishedDate: year,
            categories: ["Classics"],
            thumbnailURL: coverURL(id: id),
            informationURL: URL(string: "https://www.gutenberg.org/ebooks/\(id)"),
            gutenbergID: id
        )
    }

    static func coverURL(id: Int) -> URL? {
        URL(string: "https://www.gutenberg.org/cache/epub/\(id)/pg\(id).cover.medium.jpg")
    }

    static let classics: [Book] = [
        book(id: 1342, title: "Pride and Prejudice", author: "Jane Austen", year: "1813"),
        book(id: 84, title: "Frankenstein", author: "Mary Shelley", year: "1818"),
        book(id: 64317, title: "The Great Gatsby", author: "F. Scott Fitzgerald", year: "1925"),
        book(id: 1661, title: "The Adventures of Sherlock Holmes", author: "Arthur Conan Doyle", year: "1892"),
        book(id: 345, title: "Dracula", author: "Bram Stoker", year: "1897"),
        book(id: 174, title: "The Picture of Dorian Gray", author: "Oscar Wilde", year: "1890"),
        book(id: 1260, title: "Jane Eyre", author: "Charlotte Brontë", year: "1847"),
        book(id: 2701, title: "Moby-Dick", author: "Herman Melville", year: "1851"),
        book(id: 11, title: "Alice’s Adventures in Wonderland", author: "Lewis Carroll", year: "1865"),
        book(id: 5200, title: "Metamorphosis", author: "Franz Kafka", year: "1915"),
        book(id: 768, title: "Wuthering Heights", author: "Emily Brontë", year: "1847"),
        book(id: 98, title: "A Tale of Two Cities", author: "Charles Dickens", year: "1859")
    ]
}

struct ReaderChapter: Identifiable, Hashable {
    let id: Int
    let title: String
    let paragraphs: [String]
}

actor GutenbergService {
    enum ServiceError: LocalizedError {
        case unavailable(statusCode: Int)
        case unreadable

        var errorDescription: String? {
            switch self {
            case .unavailable(let statusCode):
                "Project Gutenberg couldn’t send this book (HTTP \(statusCode))."
            case .unreadable:
                "This book’s text couldn’t be read."
            }
        }
    }

    static let shared = GutenbergService()
    static let frontMatterTitle = "Front matter"

    private let session: URLSession
    private var lookups: [String: Int?] = [:]

    init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: Text

    func chapters(for id: Int) async throws -> [ReaderChapter] {
        let text = try await text(for: id)
        let chapters = Self.parse(text)
        guard !chapters.isEmpty else { throw ServiceError.unreadable }
        return chapters
    }

    private func text(for id: Int) async throws -> String {
        let cacheURL = try cacheDirectory().appending(path: "pg\(id).txt")
        if let cached = try? String(contentsOf: cacheURL, encoding: .utf8) {
            return cached
        }

        let urls = [
            "https://www.gutenberg.org/cache/epub/\(id)/pg\(id).txt",
            "https://www.gutenberg.org/ebooks/\(id).txt.utf-8"
        ].compactMap(URL.init(string:))

        var lastStatus = 0
        for url in urls {
            let (data, response) = try await session.data(from: url)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200...299).contains(status) else {
                lastStatus = status
                continue
            }
            guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                throw ServiceError.unreadable
            }
            try? text.write(to: cacheURL, atomically: true, encoding: .utf8)
            return text
        }
        throw ServiceError.unavailable(statusCode: lastStatus)
    }

    private func cacheDirectory() throws -> URL {
        let directory = URL.cachesDirectory.appending(path: "gutenberg", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    // MARK: Lookup

    /// Finds a Project Gutenberg edition of a catalog book through Open Library, if one exists.
    func gutenbergID(for book: Book) async -> Int? {
        if let id = book.gutenbergID { return id }
        if let cached = lookups[book.id] { return cached }

        let wanted = Self.normalized(book.title)
        guard !wanted.isEmpty else { return nil }

        var components = URLComponents(string: "https://openlibrary.org/search.json")
        var items = [
            URLQueryItem(name: "title", value: book.title),
            URLQueryItem(name: "fields", value: "title,id_project_gutenberg"),
            URLQueryItem(name: "limit", value: "10")
        ]
        if let author = book.authors.first {
            items.append(URLQueryItem(name: "author", value: author))
        }
        components?.queryItems = items

        var match: Int?
        if let url = components?.url,
           let (data, response) = try? await session.data(from: url),
           (response as? HTTPURLResponse)?.statusCode == 200,
           let result = try? JSONDecoder().decode(LookupResponse.self, from: data) {
            let candidates = result.docs.flatMap { doc -> [Int] in
                guard let title = doc.title else { return [] }
                let candidate = Self.normalized(title)
                guard candidate.hasPrefix(wanted) || wanted.hasPrefix(candidate) else { return [] }
                return doc.id_project_gutenberg?.compactMap { Int($0) } ?? []
            }
            if let language = book.language?.prefix(2).lowercased() {
                // A translation can share the original's title, so check each edition's own language.
                for id in candidates.prefix(20) where await self.languages(of: id).contains(language) {
                    match = id
                    break
                }
            } else {
                match = candidates.first
            }
        }
        lookups[book.id] = match
        return match
    }

    /// Every language Gutenberg lists for an edition; a bilingual one lists more than one.
    private func languages(of id: Int) async -> [String] {
        guard let url = URL(string: "https://www.gutenberg.org/ebooks/\(id).rdf"),
              let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let rdf = String(data: data, encoding: .utf8)
        else { return [] }
        return rdf.matches(of: /<dcterms:language>[\s\S]*?>([a-z]{2,3})<\/rdf:value>/)
            .map { String($0.1.prefix(2)) }
    }

    private struct LookupResponse: Decodable {
        struct Doc: Decodable {
            let title: String?
            let id_project_gutenberg: [String]?
        }
        let docs: [Doc]
    }

    private static func normalized(_ title: String) -> String {
        let main = title.split(separator: ";").first.map(String.init) ?? title
        return main.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    // MARK: Parsing

    static func parse(_ raw: String) -> [ReaderChapter] {
        let text = raw.replacingOccurrences(of: "\r\n", with: "\n")
        let blocks = withoutIllustrations(body(of: text))
            .components(separatedBy: "\n\n")
            .map { $0.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
            .filter { !$0.isEmpty }

        enum Block {
            case heading(String)
            case paragraph(String)
        }

        var parsed: [Block] = blocks.compactMap { lines in
            if lines.count == 1, isHeading(lines[0]) {
                return .heading(lines[0])
            }
            if lines.count == 2, isHeading(lines[0]), !isHeading(lines[1]), lines[1].count <= 60 {
                return .heading("\(lines[0]) \(lines[1])")
            }
            if lines.count > 2, lines.allSatisfy(isHeading) {
                return nil
            }
            let paragraph = cleaned(lines.joined(separator: " "))
            return paragraph.isEmpty ? nil : .paragraph(paragraph)
        }

        // A titled heading that appears again later is a table-of-contents entry.
        var laterKeys = Set<String>()
        for index in parsed.indices.reversed() {
            guard case .heading(let heading) = parsed[index] else { continue }
            let key = headingKey(heading)
            if heading.split(separator: " ").count > 1, laterKeys.contains(key) {
                parsed[index] = .paragraph("")
            }
            laterKeys.insert(key)
        }

        var sections: [(title: String, paragraphs: [String])] = [(frontMatterTitle, [])]
        var currentMajor: String?
        for block in parsed {
            switch block {
            case .heading(let heading):
                let title = displayTitle(heading)
                if heading.wholeMatch(of: /^[IVXLC]+\.?$/) != nil {
                    sections.append((currentMajor.map { "\($0) · \(title)" } ?? "Chapter \(title)", []))
                } else {
                    currentMajor = displayTitle(heading.replacing(/^[IVXLC]+\.\s+/) { _ in "" })
                    sections.append((title, []))
                }
            case .paragraph(let paragraph):
                if !paragraph.isEmpty {
                    sections[sections.count - 1].paragraphs.append(paragraph)
                }
            }
        }

        var merged: [(title: String, paragraphs: [String])] = []
        for section in sections where !section.paragraphs.isEmpty {
            let length = section.paragraphs.reduce(0) { $0 + $1.count }
            if length < 400, !merged.isEmpty {
                merged[merged.count - 1].paragraphs.append(section.title)
                merged[merged.count - 1].paragraphs.append(contentsOf: section.paragraphs)
            } else {
                merged.append(section)
            }
        }

        let partSize = merged.count <= 1 ? 60 : 300
        var chapters: [(title: String, paragraphs: [String])] = []
        for section in merged {
            guard section.paragraphs.count > partSize + partSize / 2 else {
                chapters.append(section)
                continue
            }
            for (index, start) in stride(from: 0, to: section.paragraphs.count, by: partSize).enumerated() {
                let slice = Array(section.paragraphs[start..<min(start + partSize, section.paragraphs.count)])
                let title = merged.count <= 1 ? "Part \(index + 1)" : "\(section.title), part \(index + 1)"
                chapters.append((title, slice))
            }
        }

        return chapters.enumerated().map { index, section in
            ReaderChapter(id: index, title: section.title, paragraphs: section.paragraphs)
        }
    }

    private static func headingKey(_ heading: String) -> String {
        heading.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static let headingWords: Set<String> = ["chapter", "book", "part", "letter", "stave", "volume", "act", "canto"]
    private static let minorWords: Set<String> = ["a", "an", "and", "the", "of", "in", "on", "to", "or", "at", "by", "for"]

    private static func displayTitle(_ heading: String) -> String {
        let trimmed = heading
            .trimmingCharacters(in: CharacterSet(charactersIn: "[]_ "))
            .replacing(/\.$/) { _ in "" }
        let isAllCaps = trimmed == trimmed.uppercased()
        var previousWasNumber = true
        return trimmed.split(separator: " ").map { word in
            let token = String(word)
            let bare = token.trimmingCharacters(in: .punctuationCharacters)
            defer { previousWasNumber = bare.wholeMatch(of: /[IVXLC]+|[0-9]+/) != nil }
            if bare.wholeMatch(of: /[IVXLC]+/) != nil { return token }
            let lower = token.lowercased()
            guard isAllCaps || (token == token.uppercased() && headingWords.contains(bare.lowercased())) else {
                return token
            }
            if !previousWasNumber, minorWords.contains(lower) { return lower }
            return lower.prefix(1).uppercased() + lower.dropFirst()
        }.joined(separator: " ")
    }

    private static func body(of text: String) -> String {
        var body = Substring(text)
        if let start = body.range(of: "*** START OF") {
            let lineEnd = body[start.upperBound...].firstIndex(of: "\n") ?? start.upperBound
            body = body[lineEnd...]
        }
        if let end = body.range(of: "*** END OF") {
            body = body[..<end.lowerBound]
        }
        return String(body)
    }

    private static let headingPattern = /^(chapter|book|part|stave|volume|act|canto)\s+([0-9]+|[ivxlcdm]+|[a-z-]+)\b.*$/
        .ignoresCase()
    /// "Letter 4" and "Letter the First" are sections; "Letter from Miss Mina Murray…" is a caption inside a chapter.
    private static let letterPattern = /^letter\s+([0-9]+(?:st|nd|rd|th)?|[ivxlc]+|the\s+[a-z0-9-]+)\b.*$/
        .ignoresCase()

    private static func isHeading(_ line: String) -> Bool {
        guard line.count <= 70 else { return false }
        let line = line.trimmingCharacters(in: CharacterSet(charactersIn: "[]_ "))
        if line.wholeMatch(of: headingPattern) != nil { return true }
        if line.wholeMatch(of: letterPattern) != nil { return true }
        if line.wholeMatch(of: /^[IVXLC]+\.?$/) != nil { return true }
        return line.wholeMatch(of: /^[IVXLC]+\.\s+[A-Z][A-Z0-9’',.\- ]+$/) != nil
    }

    /// Drops "[Illustration: …]" notes, keeping a chapter heading set inside one.
    private static func withoutIllustrations(_ text: String) -> String {
        text.replacing(/\[Illustration[^\[\]]*(?:\[[^\[\]]*\][^\[\]]*)*\]/) { match in
            let heading = match.output
                .split(separator: "\n")
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "[] \t")) }
                .first(where: isHeading)
            return heading.map { "\n\n\($0)\n\n" } ?? ""
        }
    }

    private static func cleaned(_ paragraph: String) -> String {
        paragraph
            .replacing(/_([^_]+)_/) { String($0.1) }
            .replacing(/\s{2,}/) { _ in " " }
            .trimmingCharacters(in: .whitespaces)
    }
}
