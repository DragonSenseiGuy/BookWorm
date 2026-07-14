import SwiftUI

struct SellView: View {
    @Environment(MarketplaceStore.self) private var marketplace
    @State private var isAddingListing = false
    @State private var editingListing: BookListing?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Button {
                        isAddingListing = true
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundStyle(Theme.accent)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("List a book")
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text("Search the catalog, set a price, and publish")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.tertiary)
                        }
                        .padding(18)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the book catalog to create a listing")

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Your listings")
                            .font(.system(.title2, design: .serif, weight: .bold))

                        if marketplace.listings.isEmpty {
                            ContentUnavailableView(
                                "Nothing for sale yet",
                                systemImage: "tag",
                                description: Text("Your published books will appear here.")
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 32)
                        } else {
                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 145, maximum: 220), spacing: 16)],
                                spacing: 20
                            ) {
                                ForEach(marketplace.listings) { listing in
                                    SellerListingCard(
                                        listing: listing,
                                        edit: { editingListing = listing },
                                        remove: { marketplace.removeListing(listing) }
                                    )
                                }
                            }
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.background)
            .navigationTitle("Sell")
            .sheet(isPresented: $isAddingListing) {
                ListingComposerView()
            }
            .sheet(item: $editingListing) { listing in
                ListingComposerView(listing: listing)
            }
        }
    }
}

struct BuyView: View {
    @Environment(MarketplaceStore.self) private var marketplace
    @State private var searchText = ""
    @State private var showingCart = false
    @State private var selectedListing: BookListing?

    private var filteredListings: [BookListing] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return marketplace.listings }
        return marketplace.listings.filter {
            $0.book.title.localizedStandardContains(query)
                || $0.book.authorText.localizedStandardContains(query)
                || $0.book.isbn13?.localizedStandardContains(query) == true
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if marketplace.listings.isEmpty {
                    ContentUnavailableView {
                        Label("No books for sale", systemImage: "storefront")
                    } description: {
                        Text("New community listings will appear here.")
                    }
                } else if filteredListings.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                } else {
                    ScrollView {
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 155, maximum: 230), spacing: 16)],
                            spacing: 20
                        ) {
                            ForEach(filteredListings) { listing in
                                MarketplaceListingCard(listing: listing) {
                                    selectedListing = listing
                                }
                            }
                        }
                        .padding(20)
                        .frame(maxWidth: 760)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .background(Theme.background)
            .navigationTitle("Buy")
            .searchable(text: $searchText, prompt: "Find used books")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingCart = true
                    } label: {
                        Label("Cart", systemImage: marketplace.cartListings.isEmpty ? "cart" : "cart.fill")
                    }
                    .badge(marketplace.cartListings.count)
                }
            }
            .sheet(isPresented: $showingCart) {
                CartView()
            }
            .sheet(item: $selectedListing) { listing in
                MarketplaceListingDetailView(listing: listing)
            }
        }
    }
}

private struct SellerListingCard: View {
    let listing: BookListing
    let edit: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            BookCover(
                title: listing.book.title,
                colors: listing.book.coverColors,
                symbol: listing.book.coverSymbol,
                imageURL: listing.book.thumbnailURL,
                cornerRadius: 10
            )
            .aspectRatio(2 / 3, contentMode: .fit)

            Text(listing.book.title)
                .font(.system(.headline, design: .serif, weight: .semibold))
                .lineLimit(2)
            Text(listing.price, format: .currency(code: "USD"))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Theme.accent)

            HStack {
                Button("Edit", action: edit)
                Spacer()
                Button("Remove", role: .destructive, action: remove)
            }
            .font(.caption.weight(.semibold))
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct MarketplaceListingCard: View {
    @Environment(MarketplaceStore.self) private var marketplace
    let listing: BookListing
    let openDetails: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            BookCover(
                title: listing.book.title,
                colors: listing.book.coverColors,
                symbol: listing.book.coverSymbol,
                imageURL: listing.book.thumbnailURL,
                cornerRadius: 10
            )
            .aspectRatio(2 / 3, contentMode: .fit)

            Text(listing.book.title)
                .font(.system(.headline, design: .serif, weight: .semibold))
                .lineLimit(2)
            Text(listing.book.authorText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            if !listing.notes.isEmpty {
                Text(listing.notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(listing.price, format: .currency(code: "USD"))
                        .font(.headline)
                    Text(listing.condition.rawValue)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    marketplace.toggleCart(listing)
                } label: {
                    Image(systemName: marketplace.isInCart(listing) ? "checkmark" : "cart.badge.plus")
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.circle)
                .accessibilityLabel(marketplace.isInCart(listing) ? "Remove from cart" : "Add to cart")
            }
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture(perform: openDetails)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Show details", openDetails)
    }
}

private struct MarketplaceListingDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(MarketplaceStore.self) private var marketplace
    let listing: BookListing

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 22) {
                            cover
                            titleAndPrice
                        }

                        VStack(alignment: .leading, spacing: 18) {
                            cover
                                .frame(maxWidth: .infinity, alignment: .center)
                            titleAndPrice
                        }
                    }

                    if !listing.notes.isEmpty {
                        detailSection("Seller notes") {
                            Text(listing.notes)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if let description = listing.book.description, !description.isEmpty {
                        detailSection("About this book") {
                            Text(description)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    bookFacts
                }
                .padding(20)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.background)
            .navigationTitle("Listing Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    marketplace.toggleCart(listing)
                } label: {
                    Label(
                        marketplace.isInCart(listing) ? "Remove from cart" : "Add to cart",
                        systemImage: marketplace.isInCart(listing) ? "checkmark" : "cart.badge.plus"
                    )
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding()
                .background(.bar)
            }
        }
    }

    private var cover: some View {
        BookCover(
            title: listing.book.title,
            colors: listing.book.coverColors,
            symbol: listing.book.coverSymbol,
            imageURL: listing.book.thumbnailURL,
            cornerRadius: 12
        )
        .frame(width: 160, height: 240)
        .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
        .accessibilityLabel("Cover of \(listing.book.title)")
    }

    private var titleAndPrice: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(listing.book.title)
                .font(.system(.largeTitle, design: .serif, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
            Text(listing.book.authorText)
                .font(.title3)
                .foregroundStyle(.secondary)
            Text(listing.price, format: .currency(code: "USD"))
                .font(.title2.bold())
                .foregroundStyle(Theme.accent)
            Label(listing.condition.rawValue, systemImage: "checkmark.seal")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var bookFacts: some View {
        if listing.book.publisher != nil || listing.book.publishedDate != nil || listing.book.pageCount != nil {
            VStack(spacing: 0) {
                if let publisher = listing.book.publisher, !publisher.isEmpty {
                    factRow("Publisher", publisher)
                }
                if let publishedDate = listing.book.publishedDate, !publishedDate.isEmpty {
                    Divider()
                    factRow("Published", publishedDate)
                }
                if let pageCount = listing.book.pageCount, pageCount > 0 {
                    Divider()
                    factRow("Pages", pageCount.formatted())
                }
            }
            .padding(.horizontal, 16)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func detailSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title2.bold())
            content()
        }
    }

    private func factRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .padding(.vertical, 14)
    }
}

private struct ListingComposerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(MarketplaceStore.self) private var marketplace
    private let listing: BookListing?
    @State private var selectedBook: Book?
    @State private var condition: BookCondition
    @State private var price: String
    @State private var notes: String

    init(listing: BookListing? = nil) {
        self.listing = listing
        _selectedBook = State(initialValue: listing?.book)
        _condition = State(initialValue: listing?.condition ?? .good)
        _price = State(initialValue: listing.map { String(format: "%.2f", $0.price) } ?? "")
        _notes = State(initialValue: listing?.notes ?? "")
    }

    private var parsedPrice: Double? {
        Double(price.replacingOccurrences(of: ",", with: "."))
    }

    var body: some View {
        NavigationStack {
            Group {
                if let selectedBook {
                    Form {
                        Section("Book") {
                            SearchResultRow(book: selectedBook)
                            Button("Choose a different book") {
                                self.selectedBook = nil
                            }
                        }

                        Section("Listing details") {
                            Picker("Condition", selection: $condition) {
                                ForEach(BookCondition.allCases) { condition in
                                    Text(condition.rawValue).tag(condition)
                                }
                            }
                            HStack(spacing: 6) {
                                Text("$")
                                    .foregroundStyle(.secondary)
                                TextField("Price in dollars", text: $price)
                                    .keyboardType(.decimalPad)
                            }
                            TextField("Notes (optional)", text: $notes, axis: .vertical)
                                .lineLimit(3...6)
                        }
                    }
                    .safeAreaInset(edge: .bottom) {
                        Button {
                            guard let parsedPrice else { return }
                            if let listing {
                                marketplace.updateListing(
                                    listing,
                                    book: selectedBook,
                                    condition: condition,
                                    price: parsedPrice,
                                    notes: notes
                                )
                            } else {
                                marketplace.addListing(
                                    book: selectedBook,
                                    condition: condition,
                                    price: parsedPrice,
                                    notes: notes
                                )
                            }
                            dismiss()
                        } label: {
                            Text(listing == nil ? "Publish listing" : "Save changes")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(parsedPrice == nil || parsedPrice ?? 0 <= 0)
                        .padding()
                        .background(.bar)
                    }
                } else {
                    BookPickerView(selection: $selectedBook)
                }
            }
            .navigationTitle(
                selectedBook == nil ? "Choose a book" : (listing == nil ? "Create listing" : "Edit listing")
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

private struct BookPickerView: View {
    @Binding var selection: Book?
    @State private var searchText = ""
    @State private var catalog = CatalogStore()

    var body: some View {
        Group {
            if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ContentUnavailableView(
                    "Find your book",
                    systemImage: "text.book.closed",
                    description: Text("Search by title, author, or ISBN to select the exact edition.")
                )
            } else if catalog.isLoading {
                ProgressView("Searching the catalog…")
            } else if let errorMessage = catalog.errorMessage {
                CatalogMessage(
                    symbol: "wifi.exclamationmark",
                    title: "Unable to Search",
                    message: errorMessage,
                    actionTitle: "Try Again"
                ) {
                    Task { await catalog.search(for: searchText) }
                }
                .padding(20)
            } else if catalog.books.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                ScrollView {
                    LazyVStack(spacing: 14) {
                        ForEach(catalog.books) { book in
                            Button {
                                selection = book
                            } label: {
                                SearchResultRow(book: book)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Selects this edition")
                        }
                    }
                    .padding(20)
                }
                .background(Theme.background)
            }
        }
        .searchable(text: $searchText, prompt: "Title, author, or ISBN")
        .task(id: searchText) {
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else {
                catalog.cancelRequest()
                return
            }

            do {
                try await Task.sleep(for: .milliseconds(350))
                try Task.checkCancellation()
                await catalog.search(for: query)
            } catch is CancellationError {
                return
            } catch {
                return
            }
        }
        .onSubmit(of: .search) {
            Task { await catalog.search(for: searchText) }
        }
        .onDisappear { catalog.cancelRequest() }
    }
}

private struct CartView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(MarketplaceStore.self) private var marketplace
    @State private var showingConfirmation = false

    var body: some View {
        NavigationStack {
            Group {
                if marketplace.cartListings.isEmpty {
                    ContentUnavailableView(
                        "Your cart is empty",
                        systemImage: "cart",
                        description: Text("Add a used book from the Buy tab.")
                    )
                } else {
                    List {
                        ForEach(marketplace.cartListings) { listing in
                            HStack(spacing: 14) {
                                BookCover(
                                    title: listing.book.title,
                                    colors: listing.book.coverColors,
                                    symbol: listing.book.coverSymbol,
                                    imageURL: listing.book.thumbnailURL
                                )
                                .frame(width: 48, height: 72)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(listing.book.title)
                                        .font(.headline)
                                    Text(listing.price, format: .currency(code: "USD"))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .swipeActions {
                                Button("Remove", role: .destructive) {
                                    marketplace.toggleCart(listing)
                                }
                            }
                        }

                        HStack {
                            Text("Total").font(.headline)
                            Spacer()
                            Text(marketplace.cartTotal, format: .currency(code: "USD"))
                                .font(.headline)
                        }
                    }
                    .safeAreaInset(edge: .bottom) {
                        Button {
                            showingConfirmation = true
                        } label: {
                            Text("Checkout")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .padding()
                        .background(.bar)
                    }
                }
            }
            .navigationTitle("Cart")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Online checkout is not configured yet", isPresented: $showingConfirmation) {
                Button("OK", role: .cancel) {}
            } message: {
                // Real checkout requires trusted server logic and verified payment webhooks.
                Text("Your cart has not been submitted and no payment was taken.")
            }
        }
    }
}
