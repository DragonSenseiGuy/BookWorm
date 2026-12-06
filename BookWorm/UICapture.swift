#if DEBUG
import SwiftUI

/// Opens the app on one fixed screen with fixed data, for repeatable screenshots.
/// Enabled with the launch argument `-UICapture <screen>`.
enum UICapture {
    static let screen = UserDefaults.standard.string(forKey: "UICapture")
    static var isActive: Bool { screen != nil }

    static var initialTab: Int {
        switch screen {
        case "saved", "saved-empty": 1
        case "sell", "sell-empty", "composer", "picker", "signin", "signin-error": 2
        case "buy", "buy-empty", "buy-error", "cart", "cart-empty", "listing": 3
        default: 0
        }
    }

    private static let userID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    private static let otherID = UUID(uuidString: "00000000-0000-0000-0000-0000000000B2")!

    private static func cover(isbn: String) -> URL? {
        URL(string: "https://covers.openlibrary.org/b/isbn/\(isbn)-L.jpg")
    }

    static let modern: [Book] = [
        Book(id: "c-dune", title: "Dune", authors: ["Frank Herbert"],
             description: "Set on the desert planet Arrakis, Dune is the story of the boy Paul Atreides, heir to a noble family tasked with ruling an inhospitable world where the only thing of value is the “spice” melange, a drug capable of extending life and enhancing consciousness. Coveted across the known universe, melange is a prize worth killing for.",
             publisher: "Ace", publishedDate: "1965", pageCount: 688, categories: ["Science Fiction"],
             averageRating: 4.5, ratingsCount: 2841, thumbnailURL: cover(isbn: "9780441172719"), isbn13: "9780441172719"),
        Book(id: "c-hobbit", title: "The Hobbit", authors: ["J.R.R. Tolkien"], publisher: "Houghton Mifflin",
             publishedDate: "1937", pageCount: 320, categories: ["Fantasy"], thumbnailURL: cover(isbn: "9780547928227"), isbn13: "9780547928227"),
        Book(id: "c-hail", title: "Project Hail Mary", authors: ["Andy Weir"], publisher: "Ballantine",
             publishedDate: "2021", pageCount: 496, categories: ["Science Fiction"], thumbnailURL: cover(isbn: "9780593135204"), isbn13: "9780593135204"),
        Book(id: "c-circe", title: "Circe", authors: ["Madeline Miller"], publisher: "Little, Brown",
             publishedDate: "2018", pageCount: 400, categories: ["Fantasy"], thumbnailURL: cover(isbn: "9780316556347"), isbn13: "9780316556347"),
        Book(id: "c-secret", title: "The Secret History", authors: ["Donna Tartt"], publisher: "Vintage",
             publishedDate: "1992", pageCount: 576, categories: ["Fiction"], thumbnailURL: cover(isbn: "9781400031702"), isbn13: "9781400031702"),
        Book(id: "c-normal", title: "Normal People", authors: ["Sally Rooney"], publisher: "Hogarth",
             publishedDate: "2018", pageCount: 288, categories: ["Fiction"], thumbnailURL: cover(isbn: "9781984822178"), isbn13: "9781984822178"),
        Book(id: "c-piranesi", title: "Piranesi", authors: ["Susanna Clarke"], publisher: "Bloomsbury",
             publishedDate: "2020", pageCount: 272, categories: ["Fantasy"], thumbnailURL: cover(isbn: "9781635575637"), isbn13: "9781635575637"),
        Book(id: "c-wings", title: "Wings of Fire: The Dragonet Prophecy", authors: ["Tui T. Sutherland"], publisher: "Scholastic",
             publishedDate: "2012", pageCount: 336, categories: ["Fantasy"], thumbnailURL: cover(isbn: "9780545349239"), isbn13: "9780545349239"),
        Book(id: "c-educated", title: "Educated", authors: ["Tara Westover"], publisher: "Random House",
             publishedDate: "2018", pageCount: 352, categories: ["Memoir"], thumbnailURL: cover(isbn: "9780399590504"), isbn13: "9780399590504"),
    ]

    static func catalog(for request: CatalogStore.Request) -> [Book] {
        switch request {
        case .home: modern
        case .genre: Array(modern.prefix(4))
        case .search: [modern[0], modern[1], modern[2], Gutenberg.classics[0], modern[4]]
        }
    }

    private static func listing(_ n: Int, _ book: Book, seller: UUID, _ condition: BookCondition, cents: Int, notes: String) -> BookListing {
        BookListing(
            id: UUID(uuidString: "00000000-0000-0000-0000-00000000000\(n)")!, sellerID: seller, book: book,
            condition: condition, priceCents: cents, notes: notes, status: .available,
            createdAt: Date(timeIntervalSince1970: 1_780_000_000), updatedAt: Date(timeIntervalSince1970: 1_780_000_000)
        )
    }

    @MainActor
    static func makeStores() -> (library: LibraryStore, marketplace: MarketplaceStore, authentication: AuthenticationStore) {
        let suite = "bookworm.ui-capture"
        UserDefaults.standard.removePersistentDomain(forName: suite)
        let defaults = UserDefaults(suiteName: suite)!

        let library = LibraryStore(defaults: defaults)
        if screen != "saved-empty" {
            let classics = Gutenberg.classics
            for book in [modern[3], modern[1], classics[2], modern[0], classics[0]] { library.toggleSaved(book) }
            library.setProgress(0.12, for: modern[0])
            library.setProgress(1, for: modern[1])
            library.setProgress(0.34, for: classics[1])
            library.setProgress(0.62, for: classics[0])
        }

        let conditions = BookCondition.allCases
        let available = [
            listing(1, modern[0], seller: otherID, conditions[0], cents: 850, notes: "Paperback. Light wear on the spine, no writing inside."),
            listing(2, modern[7], seller: otherID, conditions[1 % conditions.count], cents: 1000, notes: "Read once."),
            listing(3, modern[2], seller: otherID, conditions[0], cents: 1425, notes: "Hardcover with dust jacket."),
            listing(4, Gutenberg.classics[0], seller: otherID, conditions[2 % conditions.count], cents: 400, notes: ""),
            listing(5, modern[4], seller: otherID, conditions[1 % conditions.count], cents: 1199, notes: ""),
        ]
        let mine = [
            listing(6, modern[3], seller: userID, conditions[0], cents: 900, notes: "Like new, read once."),
            listing(7, modern[5], seller: userID, conditions[1 % conditions.count], cents: 650, notes: ""),
        ]
        let marketplace = MarketplaceStore(defaults: defaults)
        let isEmpty = screen?.hasSuffix("-empty") == true || screen == "buy-error"
        marketplace.loadCaptureFixture(
            userID: userID,
            available: isEmpty ? [] : available,
            mine: isEmpty ? [] : mine,
            cart: isEmpty ? [] : [available[0].id, available[2].id]
        )

        let authentication = AuthenticationStore(client: nil)
        let signedIn = screen?.hasPrefix("signin") != true
        authentication.loadCaptureFixture(
            userID: signedIn ? userID : nil,
            email: signedIn ? "reader@example.com" : nil,
            error: screen == "signin-error" ? "Incorrect email or password." : nil
        )
        if screen == "buy-error" {
            marketplace.loadCaptureError("Unable to load marketplace listings. Check your connection and try again.")
        }
        return (library, marketplace, authentication)
    }
}

struct UICaptureRoot: View {
    let screen: String

    var body: some View {
        switch screen {
        case "detail":
            NavigationStack { BookDetailView(book: UICapture.modern[0]) }
        case "detail-classic":
            NavigationStack { BookDetailView(book: Gutenberg.classics[0]) }
        case "search", "search-results":
            NavigationStack { SearchResultsView() }
        case "reader", "contents":
            ReaderView(book: Gutenberg.classics[0], gutenbergID: 1342)
        default:
            ContentView()
        }
    }
}
#endif
