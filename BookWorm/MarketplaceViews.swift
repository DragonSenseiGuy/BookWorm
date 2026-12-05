import SwiftUI

struct SellView: View {
    @Environment(AuthenticationStore.self) private var authentication
    @Environment(MarketplaceStore.self) private var marketplace
    @State private var isAddingListing = false
    @State private var editingListing: BookListing?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if let errorMessage = marketplace.errorMessage {
                        MarketplaceErrorBanner(message: errorMessage) {
                            guard let userID = authentication.userID else { return }
                            Task { await marketplace.refresh(for: userID) }
                        }
                    }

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
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(Theme.hairline, lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the book catalog to create a listing")

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Your listings")
                            .font(.system(.title2, design: .serif, weight: .bold))

                        if marketplace.isLoading && marketplace.myListings.isEmpty {
                            ProgressView("Loading your listings…")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 32)
                        } else if marketplace.myListings.isEmpty {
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
                                ForEach(marketplace.myListings) { listing in
                                    SellerListingCard(
                                        listing: listing,
                                        edit: { editingListing = listing },
                                        remove: {
                                            guard let userID = authentication.userID else { return }
                                            Task { await marketplace.removeListing(listing, sellerID: userID) }
                                        }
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
            .refreshable {
                guard let userID = authentication.userID else { return }
                await marketplace.refresh(for: userID)
            }
            .background(Theme.background)
            .navigationTitle("Sell")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Refresh", systemImage: "arrow.clockwise") {
                        guard let userID = authentication.userID else { return }
                        Task { await marketplace.refresh(for: userID) }
                    }
                    .disabled(marketplace.isLoading)
                }
                ToolbarItem(placement: .primaryAction) {
                    MarketplaceAccountMenu()
                }
            }
            .sheet(isPresented: $isAddingListing) {
                ListingComposerView()
            }
            .sheet(item: $editingListing) { listing in
                ListingComposerView(listing: listing)
            }
            .alert("Unable to remove listing", isPresented: Binding(
                get: {
                    marketplace.mutationErrorMessage != nil
                        && !isAddingListing
                        && editingListing == nil
                },
                set: { if !$0 { marketplace.clearMutationError() } }
            )) {
                Button("OK", role: .cancel) { marketplace.clearMutationError() }
            } message: {
                Text(marketplace.mutationErrorMessage ?? "Please try again.")
            }
        }
    }
}

struct BuyView: View {
    @Environment(AuthenticationStore.self) private var authentication
    @Environment(MarketplaceStore.self) private var marketplace
    @State private var searchText = ""
    @State private var showingCart = false
    @State private var selectedListing: BookListing?

    private var filteredListings: [BookListing] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return marketplace.availableListings }
        return marketplace.availableListings.filter {
            $0.book.title.localizedStandardContains(query)
                || $0.book.authorText.localizedStandardContains(query)
                || $0.book.isbn13?.localizedStandardContains(query) == true
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if marketplace.isLoading && marketplace.availableListings.isEmpty {
                    ProgressView("Loading books for sale…")
                } else if let errorMessage = marketplace.errorMessage,
                          marketplace.availableListings.isEmpty {
                    MarketplaceErrorBanner(message: errorMessage) {
                        guard let userID = authentication.userID else { return }
                        Task { await marketplace.refresh(for: userID) }
                    }
                    .padding(20)
                } else if marketplace.availableListings.isEmpty {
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
            .refreshable {
                guard let userID = authentication.userID else { return }
                await marketplace.refresh(for: userID)
            }
            .background(Theme.background)
            .safeAreaInset(edge: .top) {
                if let errorMessage = marketplace.errorMessage,
                   !marketplace.availableListings.isEmpty {
                    MarketplaceErrorBanner(message: errorMessage) {
                        guard let userID = authentication.userID else { return }
                        Task { await marketplace.refresh(for: userID) }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }
            }
            .navigationTitle("Buy")
            .searchable(text: $searchText, prompt: "Find used books")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Refresh", systemImage: "arrow.clockwise") {
                        guard let userID = authentication.userID else { return }
                        Task { await marketplace.refresh(for: userID) }
                    }
                    .disabled(marketplace.isLoading)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingCart = true
                    } label: {
                        Label("Cart", systemImage: marketplace.cartListings.isEmpty ? "cart" : "cart.fill")
                    }
                    .badge(marketplace.cartListings.count)
                }
                ToolbarItem(placement: .secondaryAction) {
                    MarketplaceAccountMenu()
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
                .font(.system(.headline, design: .serif, weight: .bold))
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
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        }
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
                .font(.system(.headline, design: .serif, weight: .bold))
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
                    Text(listing.condition.title)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if marketplace.canAddToCart(listing) {
                    Button {
                        marketplace.toggleCart(listing)
                    } label: {
                        Image(systemName: marketplace.isInCart(listing) ? "checkmark" : "cart.badge.plus")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(marketplace.isInCart(listing) ? Theme.accent : Theme.inkSurface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(marketplace.isInCart(listing) ? "Remove from cart" : "Add to cart")
                } else {
                    Text("Your listing")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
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
                if marketplace.canAddToCart(listing) {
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
                .buttonStyle(.ink)
                .padding()
                .background(.bar)
                }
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
            Label(listing.condition.title, systemImage: "checkmark.seal")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var bookFacts: some View {
        let rows = [
            listing.book.publisher.flatMap { $0.isEmpty ? nil : ("Publisher", $0) },
            listing.book.publishedDate.flatMap { $0.isEmpty ? nil : ("Published", $0) },
            listing.book.pageCount.flatMap { $0 > 0 ? ("Pages", $0.formatted()) : nil }
        ].compactMap { $0 }

        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 {
                        Divider()
                    }
                    factRow(row.0, row.1)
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
    @Environment(AuthenticationStore.self) private var authentication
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
        _price = State(initialValue: listing.map { NSDecimalNumber(decimal: $0.price).stringValue } ?? "")
        _notes = State(initialValue: listing?.notes ?? "")
    }

    private var parsedPriceCents: Int? {
        let normalized = price.replacingOccurrences(of: ",", with: ".")
        guard let decimal = Decimal(string: normalized), decimal > 0 else { return nil }
        var cents = decimal * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &cents, 0, .plain)
        guard cents == rounded, rounded <= Decimal(Int32.max) else { return nil }
        return NSDecimalNumber(decimal: rounded).intValue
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
                                    Text(condition.title).tag(condition)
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
                            guard let priceCents = parsedPriceCents, let sellerID = authentication.userID else { return }
                            Task {
                                let didSave: Bool
                                if let listing {
                                    didSave = await marketplace.updateListing(
                                        listing,
                                        sellerID: sellerID,
                                        book: selectedBook,
                                        condition: condition,
                                        priceCents: priceCents,
                                        notes: notes
                                    )
                                } else {
                                    didSave = await marketplace.addListing(
                                        sellerID: sellerID,
                                        book: selectedBook,
                                        condition: condition,
                                        priceCents: priceCents,
                                        notes: notes
                                    )
                                }
                                if didSave {
                                    dismiss()
                                }
                            }
                        } label: {
                            if marketplace.isSaving {
                                ProgressView()
                                    .frame(maxWidth: .infinity)
                            } else {
                                Text(listing == nil ? "Publish listing" : "Save changes")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(parsedPriceCents == nil || marketplace.isSaving)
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
            .alert("Unable to save listing", isPresented: Binding(
                get: { marketplace.mutationErrorMessage != nil },
                set: { if !$0 { marketplace.clearMutationError() } }
            )) {
                Button("OK", role: .cancel) { marketplace.clearMutationError() }
            } message: {
                Text(marketplace.mutationErrorMessage ?? "Please try again.")
            }
        }
    }
}

private struct MarketplaceErrorBanner: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Label("Unable to load listings", systemImage: "wifi.exclamationmark")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .multilineTextAlignment(.center)
            Button("Try Again", action: retry)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                                    imageURL: listing.book.thumbnailURL,
                                    showsTitle: false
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
