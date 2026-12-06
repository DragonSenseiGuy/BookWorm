import Foundation
import Observation
import Supabase

enum BookCondition: String, Codable, CaseIterable, Identifiable {
    case likeNew
    case good
    case fair

    var id: Self { self }

    var title: String {
        switch self {
        case .likeNew: "Like new"
        case .good: "Good"
        case .fair: "Fair"
        }
    }
}

enum ListingStatus: String, Codable, CaseIterable {
    case available
    case reserved
    case sold
    case removed
}

struct BookListing: Identifiable, Hashable {
    let id: UUID
    let sellerID: UUID
    let book: Book
    let condition: BookCondition
    let priceCents: Int
    let notes: String
    let status: ListingStatus
    let createdAt: Date
    let updatedAt: Date

    var price: Decimal {
        Decimal(priceCents) / 100
    }
}

private struct ListingRowDTO: Codable {
    let id: UUID
    let sellerID: UUID
    let googleVolumeID: String
    let title: String
    let authors: [String]
    let description: String?
    let publisher: String?
    let publishedDate: String?
    let pageCount: Int?
    let categories: [String]
    let averageRating: Double?
    let ratingsCount: Int?
    let thumbnailURL: String?
    let previewURL: String?
    let informationURL: String?
    let isbn13: String?
    let condition: BookCondition
    let priceCents: Int
    let sellerNotes: String
    let status: ListingStatus
    let createdAt: Date
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case sellerID = "seller_id"
        case googleVolumeID = "google_volume_id"
        case title, authors, description, publisher
        case publishedDate = "published_date"
        case pageCount = "page_count"
        case categories
        case averageRating = "average_rating"
        case ratingsCount = "ratings_count"
        case thumbnailURL = "thumbnail_url"
        case previewURL = "preview_url"
        case informationURL = "information_url"
        case isbn13, condition
        case priceCents = "price_cents"
        case sellerNotes = "seller_notes"
        case status
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    var listing: BookListing {
        BookListing(
            id: id,
            sellerID: sellerID,
            book: Book(
                id: googleVolumeID,
                title: title,
                authors: authors,
                description: description,
                publisher: publisher,
                publishedDate: publishedDate,
                pageCount: pageCount,
                categories: categories,
                averageRating: averageRating,
                ratingsCount: ratingsCount,
                thumbnailURL: Self.webURL(from: thumbnailURL),
                previewURL: Self.webURL(from: previewURL),
                informationURL: Self.webURL(from: informationURL),
                isbn13: isbn13
            ),
            condition: condition,
            priceCents: priceCents,
            notes: sellerNotes,
            status: status,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    private static func webURL(from value: String?) -> URL? {
        guard
            let value,
            let url = URL(string: value),
            url.scheme == "https" || url.scheme == "http",
            url.host != nil
        else { return nil }
        return url
    }
}

private struct ListingInsertDTO: Encodable {
    let sellerID: UUID
    let googleVolumeID: String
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
    let condition: BookCondition
    let priceCents: Int
    let sellerNotes: String

    enum CodingKeys: String, CodingKey {
        case sellerID = "seller_id"
        case googleVolumeID = "google_volume_id"
        case title, authors, description, publisher
        case publishedDate = "published_date"
        case pageCount = "page_count"
        case categories
        case averageRating = "average_rating"
        case ratingsCount = "ratings_count"
        case thumbnailURL = "thumbnail_url"
        case previewURL = "preview_url"
        case informationURL = "information_url"
        case isbn13, condition
        case priceCents = "price_cents"
        case sellerNotes = "seller_notes"
    }

    init(sellerID: UUID, book: Book, condition: BookCondition, priceCents: Int, notes: String) {
        self.sellerID = sellerID
        googleVolumeID = book.id
        title = book.title
        authors = book.authors
        description = book.description
        publisher = book.publisher
        publishedDate = book.publishedDate
        pageCount = book.pageCount
        categories = book.categories
        averageRating = book.averageRating
        ratingsCount = book.ratingsCount
        thumbnailURL = book.thumbnailURL
        previewURL = book.previewURL
        informationURL = book.informationURL
        isbn13 = book.isbn13
        self.condition = condition
        self.priceCents = priceCents
        sellerNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct ListingUpdateDTO: Encodable {
    let googleVolumeID: String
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
    let condition: BookCondition
    let priceCents: Int
    let sellerNotes: String

    enum CodingKeys: String, CodingKey {
        case googleVolumeID = "google_volume_id"
        case title, authors, description, publisher
        case publishedDate = "published_date"
        case pageCount = "page_count"
        case categories
        case averageRating = "average_rating"
        case ratingsCount = "ratings_count"
        case thumbnailURL = "thumbnail_url"
        case previewURL = "preview_url"
        case informationURL = "information_url"
        case isbn13, condition
        case priceCents = "price_cents"
        case sellerNotes = "seller_notes"
    }

    init(book: Book, condition: BookCondition, priceCents: Int, notes: String) {
        googleVolumeID = book.id
        title = book.title
        authors = book.authors
        description = book.description
        publisher = book.publisher
        publishedDate = book.publishedDate
        pageCount = book.pageCount
        categories = book.categories
        averageRating = book.averageRating
        ratingsCount = book.ratingsCount
        thumbnailURL = book.thumbnailURL
        previewURL = book.previewURL
        informationURL = book.informationURL
        isbn13 = book.isbn13
        self.condition = condition
        self.priceCents = priceCents
        sellerNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct MarketplaceRepository {
    let client: SupabaseClient

    func fetchAvailableListings() async throws -> [BookListing] {
        let rows: [ListingRowDTO] = try await client
            .from("listings")
            .select()
            .eq("status", value: ListingStatus.available.rawValue)
            .order("created_at", ascending: false)
            .execute()
            .value
        return rows.map(\.listing)
    }

    func fetchListings(sellerID: UUID) async throws -> [BookListing] {
        let rows: [ListingRowDTO] = try await client
            .from("listings")
            .select()
            .eq("seller_id", value: sellerID.uuidString)
            .order("created_at", ascending: false)
            .execute()
            .value
        return rows.map(\.listing)
    }

    func createListing(
        sellerID: UUID,
        book: Book,
        condition: BookCondition,
        priceCents: Int,
        notes: String
    ) async throws -> BookListing {
        let row: ListingRowDTO = try await client
            .from("listings")
            .insert(
                ListingInsertDTO(
                    sellerID: sellerID,
                    book: book,
                    condition: condition,
                    priceCents: priceCents,
                    notes: notes
                )
            )
            .select()
            .single()
            .execute()
            .value
        return row.listing
    }

    func updateListing(
        _ listing: BookListing,
        sellerID: UUID,
        book: Book,
        condition: BookCondition,
        priceCents: Int,
        notes: String
    ) async throws -> BookListing {
        let row: ListingRowDTO = try await client
            .from("listings")
            .update(
                ListingUpdateDTO(
                    book: book,
                    condition: condition,
                    priceCents: priceCents,
                    notes: notes
                )
            )
            .eq("id", value: listing.id.uuidString)
            .eq("seller_id", value: sellerID.uuidString)
            .select()
            .single()
            .execute()
            .value
        return row.listing
    }

    func removeListing(_ listing: BookListing, sellerID: UUID) async throws {
        let removed: [ListingRowDTO] = try await client
            .from("listings")
            .delete()
            .eq("id", value: listing.id.uuidString)
            .eq("seller_id", value: sellerID.uuidString)
            .maxAffected(1)
            .execute()
            .value
        guard removed.count == 1 else {
            throw MarketplaceError.mutationNotAllowed
        }
    }
}

private enum MarketplaceError: LocalizedError {
    case unavailable
    case mutationNotAllowed

    var errorDescription: String? {
        switch self {
        case .unavailable:
            "The marketplace is not configured on this device."
        case .mutationNotAllowed:
            "The listing was not changed. Refresh and try again."
        }
    }
}

@MainActor
@Observable
final class MarketplaceStore {
    private(set) var availableListings: [BookListing] = []
    private(set) var myListings: [BookListing] = []
    private(set) var cartListingIDs: [UUID] = []
    private(set) var isLoading = false
    private(set) var isSaving = false
    private(set) var errorMessage: String?
    private(set) var mutationErrorMessage: String?

    private let repository: MarketplaceRepository?
    private let client: SupabaseClient?
    private let configurationError: String?
    private let defaults: UserDefaults
    private let cartStorageKey = "bookworm.marketplace-cart.v1"
    private var currentUserID: UUID?
    private var accountGeneration = 0
    private var refreshGeneration = 0
    private var realtimeRevision = 0
    private var refreshTask: Task<Void, Never>?
    private var mutationTask: Task<Bool, Never>?
    private var mutationRunID: UUID?
    private var realtimeTask: Task<Void, Never>?
    private var realtimeUserID: UUID?
    private var realtimeChannel: RealtimeChannelV2?
    private var realtimeRunID: UUID?
    private var isCaptureFixture = false

    init(
        client: SupabaseClient? = nil,
        configurationError: String? = nil,
        defaults: UserDefaults = .standard
    ) {
        self.client = client
        repository = client.map(MarketplaceRepository.init(client:))
        self.configurationError = configurationError
        self.defaults = defaults
        restoreCart()
    }

    var cartListings: [BookListing] {
        cartListingIDs.compactMap { id in availableListings.first { $0.id == id } }
    }

    var cartTotal: Decimal {
        cartListings.reduce(Decimal.zero) { $0 + $1.price }
    }

    func canAddToCart(_ listing: BookListing) -> Bool {
        guard let current = availableListings.first(where: { $0.id == listing.id }) else { return false }
        return current.status == .available && current.sellerID != currentUserID
    }

    func refresh(for userID: UUID) async {
        if isCaptureFixture { return }
        guard currentUserID == userID else { return }
        startRealtime(for: userID)
        refreshTask?.cancel()
        let task = Task { [weak self] in
            guard let self else { return }
            await self.loadListings(for: userID)
        }
        refreshTask = task
        await task.value
    }

    func startRealtime(for userID: UUID) {
        if isCaptureFixture { return }
        guard currentUserID == userID else { return }
        guard realtimeUserID != userID || realtimeTask == nil else { return }

        stopRealtime()
        let runID = UUID()
        realtimeUserID = userID
        realtimeRunID = runID
        realtimeTask = Task { [weak self] in
            await self?.runRealtime(for: userID, runID: runID)
        }
    }

    func refreshWhenActive(for userID: UUID) async {
        guard currentUserID == userID else { return }
        startRealtime(for: userID)
        await refresh(for: userID)
    }

    private func loadListings(for userID: UUID) async {
        guard currentUserID == userID else { return }
        refreshGeneration += 1
        let generation = refreshGeneration
        guard let repository else {
            errorMessage = configurationError ?? MarketplaceError.unavailable.localizedDescription
            return
        }

        isLoading = true
        errorMessage = nil
        defer {
            if refreshGeneration == generation {
                isLoading = false
            }
        }

        do {
            while currentUserID == userID, refreshGeneration == generation {
                let revision = realtimeRevision
                let available = try await repository.fetchAvailableListings()
                try Task.checkCancellation()
                let mine = try await repository.fetchListings(sellerID: userID)
                try Task.checkCancellation()
                guard currentUserID == userID, refreshGeneration == generation else { return }
                guard realtimeRevision == revision else { continue }
                availableListings = available.filter { $0.sellerID != userID }
                myListings = mine
                discardStaleCartIDs()
                return
            }
        } catch is CancellationError {
            return
        } catch {
            guard currentUserID == userID, refreshGeneration == generation else { return }
            errorMessage = "Unable to load marketplace listings. Check your connection and try again."
        }
    }

    func addListing(
        sellerID: UUID,
        book: Book,
        condition: BookCondition,
        priceCents: Int,
        notes: String
    ) async -> Bool {
        guard currentUserID == sellerID, let repository else {
            errorMessage = configurationError ?? MarketplaceError.unavailable.localizedDescription
            return false
        }

        return await performMutation(for: sellerID) { [self] runID, accountGeneration in
            let listing = try await repository.createListing(
                sellerID: sellerID,
                book: book,
                condition: condition,
                priceCents: priceCents,
                notes: notes
            )
            try ensureMutationIsActive(
                runID: runID,
                userID: sellerID,
                accountGeneration: accountGeneration
            )
            refreshGeneration += 1
            isLoading = false
            replace(listing, in: &myListings)
            myListings.sort { $0.createdAt > $1.createdAt }
        }
    }

    func updateListing(
        _ listing: BookListing,
        sellerID: UUID,
        book: Book,
        condition: BookCondition,
        priceCents: Int,
        notes: String
    ) async -> Bool {
        guard currentUserID == sellerID, let repository else {
            errorMessage = configurationError ?? MarketplaceError.unavailable.localizedDescription
            return false
        }

        return await performMutation(for: sellerID) { [self] runID, accountGeneration in
            let updated = try await repository.updateListing(
                listing,
                sellerID: sellerID,
                book: book,
                condition: condition,
                priceCents: priceCents,
                notes: notes
            )
            try ensureMutationIsActive(
                runID: runID,
                userID: sellerID,
                accountGeneration: accountGeneration
            )
            refreshGeneration += 1
            isLoading = false
            replace(updated, in: &myListings)
            availableListings.removeAll { $0.id == updated.id }
            discardStaleCartIDs()
        }
    }

    func removeListing(_ listing: BookListing, sellerID: UUID) async -> Bool {
        guard currentUserID == sellerID, let repository else {
            errorMessage = configurationError ?? MarketplaceError.unavailable.localizedDescription
            return false
        }

        return await performMutation(for: sellerID) { [self] runID, accountGeneration in
            try await repository.removeListing(listing, sellerID: sellerID)
            try ensureMutationIsActive(
                runID: runID,
                userID: sellerID,
                accountGeneration: accountGeneration
            )
            refreshGeneration += 1
            isLoading = false
            myListings.removeAll { $0.id == listing.id }
            availableListings.removeAll { $0.id == listing.id }
            cartListingIDs.removeAll { $0 == listing.id }
            persistCart()
        }
    }

    func isInCart(_ listing: BookListing) -> Bool {
        cartListingIDs.contains(listing.id)
    }

    func toggleCart(_ listing: BookListing) {
        if isInCart(listing) {
            cartListingIDs.removeAll { $0 == listing.id }
        } else if canAddToCart(listing) {
            cartListingIDs.append(listing.id)
        }
        persistCart()
    }

    func clearUserSpecificState() {
        prepare(for: nil)
        cartListingIDs = []
        persistCart()
    }

    func prepare(for userID: UUID?) {
        if isCaptureFixture { return }
        guard currentUserID != userID else { return }
        refreshTask?.cancel()
        refreshTask = nil
        mutationTask?.cancel()
        mutationTask = nil
        mutationRunID = nil
        stopRealtime()
        currentUserID = userID
        accountGeneration += 1
        refreshGeneration += 1
        availableListings = []
        myListings = []
        errorMessage = nil
        mutationErrorMessage = nil
        isLoading = false
        isSaving = false
    }

    func clearMutationError() {
        mutationErrorMessage = nil
    }

    private func performMutation(
        for userID: UUID,
        _ mutation: @escaping (UUID, Int) async throws -> Void
    ) async -> Bool {
        mutationTask?.cancel()
        let generation = accountGeneration
        let runID = UUID()
        mutationRunID = runID
        isSaving = true
        mutationErrorMessage = nil
        let task = Task { [weak self] in
            do {
                try Task.checkCancellation()
                try await mutation(runID, generation)
                try Task.checkCancellation()
                return self?.currentUserID == userID
                    && self?.accountGeneration == generation
                    && self?.mutationRunID == runID
            } catch is CancellationError {
                return false
            } catch {
                guard self?.currentUserID == userID,
                      self?.accountGeneration == generation,
                      self?.mutationRunID == runID else {
                    return false
                }
                self?.mutationErrorMessage = "Unable to save the listing. Check your connection and try again."
                return false
            }
        }
        mutationTask = task
        let result = await task.value
        if currentUserID == userID, accountGeneration == generation, mutationRunID == runID {
            isSaving = false
            mutationTask = nil
            mutationRunID = nil
        }
        return result
    }

    private func ensureMutationIsActive(
        runID: UUID,
        userID: UUID,
        accountGeneration: Int
    ) throws {
        try Task.checkCancellation()
        guard currentUserID == userID,
              self.accountGeneration == accountGeneration,
              mutationRunID == runID else {
            throw CancellationError()
        }
    }

    private func replace(_ listing: BookListing, in listings: inout [BookListing]) {
        guard let index = listings.firstIndex(where: { $0.id == listing.id }) else {
            listings.insert(listing, at: 0)
            return
        }
        listings[index] = listing
    }

    private func runRealtime(for userID: UUID, runID: UUID) async {
        guard let client, currentUserID == userID else { return }

        let channel = client.channel("marketplace-listings-\(userID.uuidString)-\(runID.uuidString)")
        let changes = channel.postgresChange(
            AnyAction.self,
            schema: "public",
            table: "listings"
        )
        let invalidations = channel.postgresChange(
            AnyAction.self,
            schema: "public",
            table: "listing_invalidations"
        )
        let connectionStatuses = client.realtimeV2.statusChange
        realtimeChannel = channel

        do {
            try await channel.subscribeWithError()
            try Task.checkCancellation()
            guard currentUserID == userID, realtimeUserID == userID, realtimeRunID == runID else {
                await client.removeChannel(channel)
                return
            }

            await refresh(for: userID)

            await withTaskGroup(of: Void.self) { group in
                group.addTask { [weak self] in
                    for await change in changes {
                        guard !Task.isCancelled else { return }
                        await self?.apply(change, for: userID, runID: runID)
                    }
                }
                group.addTask { [weak self] in
                    for await invalidation in invalidations {
                        guard !Task.isCancelled else { return }
                        await self?.apply(invalidation: invalidation, for: userID, runID: runID)
                    }
                }
                group.addTask { [weak self] in
                    var hasConnected = false
                    for await status in connectionStatuses {
                        guard !Task.isCancelled else { return }
                        guard status == .connected else { continue }
                        if hasConnected {
                            await self?.refreshAfterReconnect(for: userID, runID: runID)
                        } else {
                            hasConnected = true
                        }
                    }
                }
                await group.waitForAll()
            }
        } catch is CancellationError {
            // Account changes and sign-out intentionally cancel this subscription.
        } catch {
            if currentUserID == userID, realtimeUserID == userID, realtimeRunID == runID {
                await refresh(for: userID)
                errorMessage = "Live marketplace updates are temporarily unavailable. Pull to refresh while reconnecting."
            }
        }

        await client.removeChannel(channel)
        if realtimeRunID == runID {
            realtimeChannel = nil
            realtimeTask = nil
            realtimeUserID = nil
            realtimeRunID = nil
        }
    }

    private func apply(_ action: AnyAction, for userID: UUID, runID: UUID) async {
        guard currentUserID == userID, realtimeUserID == userID, realtimeRunID == runID else { return }
        realtimeRevision += 1

        do {
            switch action {
            case .insert(let insertion):
                reconcile(try insertion.decodeRecord(as: ListingRowDTO.self, decoder: realtimeDecoder).listing)
            case .update(let update):
                reconcile(try update.decodeRecord(as: ListingRowDTO.self, decoder: realtimeDecoder).listing)
            case .delete(let deletion):
                let deleted = try deletion.decodeOldRecord(as: DeletedListingDTO.self, decoder: realtimeDecoder)
                removeListing(withID: deleted.id)
            }
        } catch {
            // A canonical fetch is safer than applying a partial or malformed Realtime payload.
            await refresh(for: userID)
        }
    }

    private func apply(invalidation action: AnyAction, for userID: UUID, runID: UUID) async {
        guard currentUserID == userID, realtimeUserID == userID, realtimeRunID == runID else { return }
        realtimeRevision += 1

        do {
            let invalidation: ListingInvalidationDTO
            switch action {
            case .insert(let insertion):
                invalidation = try insertion.decodeRecord(
                    as: ListingInvalidationDTO.self,
                    decoder: realtimeDecoder
                )
            case .update(let update):
                invalidation = try update.decodeRecord(
                    as: ListingInvalidationDTO.self,
                    decoder: realtimeDecoder
                )
            case .delete:
                return
            }
            removeListing(
                withID: invalidation.listingID,
                unlessUpdatedAfter: invalidation.invalidatedAt
            )
        } catch {
            await refresh(for: userID)
        }
    }

    private func reconcile(_ listing: BookListing) {
        if let existing = (myListings + availableListings).first(where: { $0.id == listing.id }),
           existing.updatedAt > listing.updatedAt {
            return
        }

        if listing.sellerID == currentUserID {
            replace(listing, in: &myListings)
            myListings.sort { $0.createdAt > $1.createdAt }
            availableListings.removeAll { $0.id == listing.id }
        } else if listing.status == .available {
            replace(listing, in: &availableListings)
            availableListings.sort { $0.createdAt > $1.createdAt }
            myListings.removeAll { $0.id == listing.id }
        } else {
            removeListing(withID: listing.id)
        }
        discardStaleCartIDs()
    }

    private func removeListing(withID id: UUID, unlessUpdatedAfter invalidatedAt: Date? = nil) {
        if let invalidatedAt,
           let listing = (availableListings + myListings).first(where: { $0.id == id }),
           listing.updatedAt > invalidatedAt {
            return
        }
        availableListings.removeAll { $0.id == id }
        myListings.removeAll { $0.id == id }
        if cartListingIDs.contains(id) {
            cartListingIDs.removeAll { $0 == id }
            persistCart()
        }
    }

    private func refreshAfterReconnect(for userID: UUID, runID: UUID) async {
        guard currentUserID == userID, realtimeUserID == userID, realtimeRunID == runID else { return }
        await refresh(for: userID)
    }

    private func stopRealtime() {
        realtimeTask?.cancel()
        realtimeTask = nil
        realtimeUserID = nil
        realtimeRunID = nil

        guard let channel = realtimeChannel, let client else { return }
        realtimeChannel = nil
        Task { await client.removeChannel(channel) }
    }

    private var realtimeDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            if let date = try? Date(value, strategy: .iso8601) {
                return date
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid Supabase timestamp"
            )
        }
        return decoder
    }

    private func discardStaleCartIDs() {
        let validIDs = Set(
            availableListings
                .filter { $0.sellerID != currentUserID }
                .map(\.id)
        )
        cartListingIDs = cartListingIDs.filter(validIDs.contains)
        persistCart()
    }

    private func restoreCart() {
        guard
            let data = defaults.data(forKey: cartStorageKey),
            let ids = try? JSONDecoder().decode([UUID].self, from: data)
        else { return }
        cartListingIDs = ids
    }

    private func persistCart() {
        guard let data = try? JSONEncoder().encode(cartListingIDs) else { return }
        defaults.set(data, forKey: cartStorageKey)
    }
}

private struct DeletedListingDTO: Decodable {
    let id: UUID
}

private struct ListingInvalidationDTO: Decodable {
    let listingID: UUID
    let invalidatedAt: Date

    enum CodingKeys: String, CodingKey {
        case listingID = "listing_id"
        case invalidatedAt = "invalidated_at"
    }
}

#if DEBUG
extension MarketplaceStore {
    /// Fixed listings for screenshot capture; disables network refresh.
    func loadCaptureFixture(userID: UUID, available: [BookListing], mine: [BookListing], cart: [UUID]) {
        isCaptureFixture = true
        currentUserID = userID
        availableListings = available
        myListings = mine
        cartListingIDs = cart
    }

    func loadCaptureError(_ message: String) {
        errorMessage = message
    }
}
#endif
