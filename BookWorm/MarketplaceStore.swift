import Foundation
import Observation

enum BookCondition: String, Codable, CaseIterable, Identifiable {
    case likeNew = "Like new"
    case good = "Good"
    case fair = "Fair"

    var id: Self { self }
}

struct BookListing: Codable, Identifiable, Hashable {
    let id: UUID
    let book: Book
    let condition: BookCondition
    let price: Double
    let notes: String
    let createdAt: Date
}

@MainActor
@Observable
final class MarketplaceStore {
    private struct StoredMarketplace: Codable {
        var listings: [BookListing]
        var cartListingIDs: [UUID]
    }

    private(set) var listings: [BookListing] = []
    private(set) var cartListingIDs: [UUID] = []

    private let defaults: UserDefaults
    private let storageKey = "bookworm.local-marketplace.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        restore()
    }

    var cartListings: [BookListing] {
        cartListingIDs.compactMap { id in listings.first { $0.id == id } }
    }

    var cartTotal: Double {
        cartListings.reduce(0) { $0 + $1.price }
    }

    func addListing(book: Book, condition: BookCondition, price: Double, notes: String) {
        let listing = BookListing(
            id: UUID(),
            book: book,
            condition: condition,
            price: price,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: .now
        )
        listings.insert(listing, at: 0)
        persist()
    }

    func updateListing(
        _ listing: BookListing,
        book: Book,
        condition: BookCondition,
        price: Double,
        notes: String
    ) {
        guard let index = listings.firstIndex(where: { $0.id == listing.id }) else { return }
        listings[index] = BookListing(
            id: listing.id,
            book: book,
            condition: condition,
            price: price,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: listing.createdAt
        )
        persist()
    }

    func removeListing(_ listing: BookListing) {
        listings.removeAll { $0.id == listing.id }
        cartListingIDs.removeAll { $0 == listing.id }
        persist()
    }

    func isInCart(_ listing: BookListing) -> Bool {
        cartListingIDs.contains(listing.id)
    }

    func toggleCart(_ listing: BookListing) {
        if isInCart(listing) {
            cartListingIDs.removeAll { $0 == listing.id }
        } else {
            cartListingIDs.append(listing.id)
        }
        persist()
    }

    func checkout() {
        let purchasedIDs = Set(cartListingIDs)
        listings.removeAll { purchasedIDs.contains($0.id) }
        cartListingIDs.removeAll()
        persist()
    }

    private func restore() {
        guard
            let data = defaults.data(forKey: storageKey),
            let stored = try? JSONDecoder().decode(StoredMarketplace.self, from: data)
        else { return }

        listings = stored.listings.sorted { $0.createdAt > $1.createdAt }
        let listingIDs = Set(listings.map(\.id))
        cartListingIDs = stored.cartListingIDs.filter(listingIDs.contains)
    }

    private func persist() {
        let stored = StoredMarketplace(listings: listings, cartListingIDs: cartListingIDs)
        guard let data = try? JSONEncoder().encode(stored) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
