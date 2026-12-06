import SwiftUI

struct SellView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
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
                            Image(systemName: "plus")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Theme.background)
                                .frame(width: 36, height: 36)
                                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("List a book")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                Text("Find the edition, set a price, publish.")
                                    .font(.footnote)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .padding(14)
                        .card()
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the book catalog to create a listing")

                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader("Your listings")

                        if marketplace.isLoading && marketplace.myListings.isEmpty {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 32)
                        } else if marketplace.myListings.isEmpty {
                            StatusMessage(
                                symbol: "tag",
                                title: "Nothing listed yet",
                                message: "Books you put up for sale will appear here."
                            )
                        } else {
                            LazyVGrid(
                                columns: Theme.coverGridColumns(for: dynamicTypeSize),
                                spacing: 24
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
                .padding(.horizontal, Theme.horizontalPadding)
                .padding(.vertical, 12)
                .readableWidth(alignment: .leading)
            }
            .refreshable {
                guard let userID = authentication.userID else { return }
                await marketplace.refresh(for: userID)
            }
            .screenBackground()
            .navigationTitle("Sell")
            #if DEBUG
            .task {
                if UICapture.screen == "composer" { editingListing = marketplace.myListings.first }
                if UICapture.screen == "picker" { isAddingListing = true }
            }
            #endif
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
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
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let errorMessage = marketplace.errorMessage,
                          marketplace.availableListings.isEmpty {
                    MarketplaceErrorBanner(message: errorMessage, fillsScreen: true) {
                        guard let userID = authentication.userID else { return }
                        Task { await marketplace.refresh(for: userID) }
                    }
                    .padding(Theme.horizontalPadding)
                    .readableWidth()
                    .frame(maxHeight: .infinity, alignment: .top)
                } else if marketplace.availableListings.isEmpty {
                    StatusMessage(
                        symbol: "books.vertical",
                        title: "No books for sale",
                        message: "Used copies listed by readers will appear here.",
                        fillsScreen: true
                    )
                    .padding(Theme.horizontalPadding)
                    .readableWidth()
                    .frame(maxHeight: .infinity, alignment: .top)
                } else if filteredListings.isEmpty {
                    StatusMessage(
                        symbol: "magnifyingglass",
                        title: "No matches",
                        message: "No listings match “\(searchText)”.",
                        fillsScreen: true
                    )
                    .padding(Theme.horizontalPadding)
                    .readableWidth()
                    .frame(maxHeight: .infinity, alignment: .top)
                } else {
                    ScrollView {
                        LazyVGrid(
                            columns: Theme.coverGridColumns(for: dynamicTypeSize),
                            spacing: 24
                        ) {
                            ForEach(filteredListings) { listing in
                                MarketplaceListingCard(listing: listing) {
                                    selectedListing = listing
                                }
                            }
                        }
                        .padding(.horizontal, Theme.horizontalPadding)
                        .padding(.vertical, 12)
                    }
                }
            }
            .refreshable {
                guard let userID = authentication.userID else { return }
                await marketplace.refresh(for: userID)
            }
            .screenBackground()
            .safeAreaInset(edge: .top) {
                if let errorMessage = marketplace.errorMessage,
                   !marketplace.availableListings.isEmpty {
                    MarketplaceErrorBanner(message: errorMessage) {
                        guard let userID = authentication.userID else { return }
                        Task { await marketplace.refresh(for: userID) }
                    }
                    .padding(.horizontal, Theme.horizontalPadding)
                    .padding(.top, 8)
                }
            }
            .navigationTitle("Buy")
            #if DEBUG
            .task {
                switch UICapture.screen {
                case "cart", "cart-empty": showingCart = true
                case "listing": selectedListing = marketplace.availableListings.first
                default: break
                }
            }
            #endif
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
        BookTile(book: listing.book) {
            HStack(alignment: .firstTextBaseline) {
                Text(listing.price, format: .currency(code: "USD"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Menu {
                    Button("Edit", systemImage: "pencil", action: edit)
                    Button("Remove", systemImage: "trash", role: .destructive, action: remove)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 32, height: 28)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Listing options for \(listing.book.title)")
            }
            .padding(.top, 4)
        }
    }
}

private struct MarketplaceListingCard: View {
    @Environment(MarketplaceStore.self) private var marketplace
    let listing: BookListing
    let openDetails: () -> Void

    var body: some View {
        Button(action: openDetails) {
            BookTile(book: listing.book) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(listing.price, format: .currency(code: "USD"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .lineLimit(1)
                    Text(marketplace.isInCart(listing) ? "\(listing.condition.title) · In cart" : listing.condition.title)
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(2)
                }
                .padding(.top, 4)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows listing details")
    }
}

private struct MarketplaceListingDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(MarketplaceStore.self) private var marketplace
    let listing: BookListing

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    HStack(alignment: .top, spacing: 18) {
                        BookCover(book: listing.book)
                            .frame(width: 112, height: 168)
                            .accessibilityLabel("Cover of \(listing.book.title)")

                        VStack(alignment: .leading, spacing: 6) {
                            Text(listing.book.title)
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(listing.book.authorText)
                                .font(.subheadline)
                                .foregroundStyle(Theme.textSecondary)
                            Text(listing.price, format: .currency(code: "USD"))
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                                .padding(.top, 6)
                            Text(listing.condition.title)
                                .font(.footnote)
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if !listing.notes.isEmpty {
                        detailSection("Seller notes") {
                            Text(listing.notes)
                                .font(.subheadline)
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if let description = listing.book.description, !description.isEmpty {
                        detailSection("About") {
                            Text(description)
                                .font(.subheadline)
                                .foregroundStyle(Theme.textSecondary)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    bookFacts
                }
                .padding(.horizontal, Theme.horizontalPadding)
                .padding(.vertical, 12)
                .readableWidth()
            }
            .screenBackground()
            .navigationTitle("Listing")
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
                        Text(marketplace.isInCart(listing) ? "Remove from cart" : "Add to cart")
                    }
                    .buttonStyle(.primary)
                    .padding(.horizontal, Theme.horizontalPadding)
                    .padding(.vertical, 12)
                    .background(Theme.background)
                }
            }
        }
    }

    @ViewBuilder
    private var bookFacts: some View {
        let rows: [(String, String)] = [
            listing.book.publisher.flatMap { $0.isEmpty ? nil : ("Publisher", $0) },
            listing.book.publishedDate.flatMap { $0.isEmpty ? nil : ("Published", $0) },
            listing.book.pageCount.flatMap { $0 > 0 ? ("Pages", $0.formatted()) : nil }
        ].compactMap { $0 }

        if !rows.isEmpty {
            detailSection("Details") {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        if index > 0 {
                            RowDivider()
                        }
                        DetailRow(label: row.0, value: row.1)
                    }
                }
                .card()
            }
        }
    }

    private func detailSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title)
            content()
        }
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
                            BookRow(book: selectedBook, detail: selectedBook.publishedDate)
                            Button("Choose a different book") {
                                self.selectedBook = nil
                            }
                        }
                        .listRowBackground(Theme.surface)

                        Section("Listing details") {
                            Picker("Condition", selection: $condition) {
                                ForEach(BookCondition.allCases) { condition in
                                    Text(condition.title).tag(condition)
                                }
                            }
                            HStack(spacing: 6) {
                                Text("$")
                                    .foregroundStyle(Theme.textSecondary)
                                TextField("Price in dollars", text: $price)
                                    .keyboardType(.decimalPad)
                            }
                            TextField("Notes (optional)", text: $notes, axis: .vertical)
                                .lineLimit(3...6)
                        }
                        .listRowBackground(Theme.surface)
                    }
                    .scrollContentBackground(.hidden)
                    .background(Theme.background)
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
                                    .tint(Theme.background)
                            } else {
                                Text(listing == nil ? "Publish listing" : "Save changes")
                            }
                        }
                        .buttonStyle(.primary)
                        .disabled(parsedPriceCents == nil || marketplace.isSaving)
                        .padding(.horizontal, Theme.horizontalPadding)
                        .padding(.vertical, 12)
                        .background(Theme.background)
                    }
                } else {
                    BookPickerView(selection: $selectedBook)
                }
            }
            .screenBackground()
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
    var fillsScreen = false
    let retry: () -> Void

    var body: some View {
        StatusMessage(
            symbol: "wifi.exclamationmark",
            title: "Couldn’t load listings",
            message: message,
            actionTitle: "Try again",
            action: retry,
            fillsScreen: fillsScreen
        )
    }
}

private struct BookPickerView: View {
    @Binding var selection: Book?
    @State private var searchText = ""
    @State private var catalog = CatalogStore()

    var body: some View {
        Group {
            if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                pickerStatus(
                    StatusMessage(
                        symbol: "magnifyingglass",
                        title: "Find your book",
                        message: "Search by title, author, or ISBN to pick the exact edition."
                    )
                )
            } else if catalog.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage = catalog.errorMessage {
                pickerStatus(
                    StatusMessage(
                        symbol: "wifi.exclamationmark",
                        title: "Couldn’t search",
                        message: errorMessage,
                        actionTitle: "Try again"
                    ) {
                        Task { await catalog.search(for: searchText) }
                    }
                )
            } else if catalog.books.isEmpty {
                pickerStatus(
                    StatusMessage(
                        symbol: "magnifyingglass",
                        title: "No results",
                        message: "Nothing matched “\(searchText)”."
                    )
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(catalog.books.enumerated()), id: \.element.id) { index, book in
                            if index > 0 {
                                RowDivider()
                            }
                            Button {
                                selection = book
                            } label: {
                                BookRow(book: book, detail: book.publishedDate)
                                    .padding(.horizontal, 14)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Selects this edition")
                        }
                    }
                    .card()
                    .padding(.horizontal, Theme.horizontalPadding)
                    .padding(.vertical, 12)
                    .readableWidth()
                }
            }
        }
        .screenBackground()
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

    private func pickerStatus(_ message: StatusMessage) -> some View {
        var message = message
        message.fillsScreen = true
        return message
            .padding(Theme.horizontalPadding)
            .readableWidth()
            .frame(maxHeight: .infinity, alignment: .top)
    }
}

private struct CartView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(MarketplaceStore.self) private var marketplace
    @State private var showingConfirmation = false

    var body: some View {
        NavigationStack {
            Group {
                if marketplace.cartListings.isEmpty {
                    StatusMessage(
                        symbol: "cart",
                        title: "Your cart is empty",
                        message: "Add a used book from the Buy tab.",
                        fillsScreen: true
                    )
                    .padding(Theme.horizontalPadding)
                    .readableWidth()
                    .frame(maxHeight: .infinity, alignment: .top)
                } else {
                    List {
                        Section {
                            ForEach(marketplace.cartListings) { listing in
                                let price = listing.price.formatted(.currency(code: "USD"))
                                Group {
                                    if dynamicTypeSize.isAccessibilitySize {
                                        BookRow(book: listing.book, detail: "\(listing.condition.title) · \(price)")
                                    } else {
                                        BookRow(book: listing.book, detail: listing.condition.title) {
                                            Text(price)
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(Theme.textPrimary)
                                                .fixedSize()
                                        }
                                    }
                                }
                                .swipeActions {
                                    Button("Remove", role: .destructive) {
                                        marketplace.toggleCart(listing)
                                    }
                                    .tint(.red)
                                }
                            }
                        }
                        .listRowBackground(Theme.surface)

                        Section {
                            HStack {
                                Text("Total")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                Spacer()
                                Text(marketplace.cartTotal, format: .currency(code: "USD"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .listRowBackground(Theme.surface)
                    }
                    .contentMargins(.top, 8, for: .scrollContent)
                    .scrollContentBackground(.hidden)
                    .safeAreaInset(edge: .bottom) {
                        Button("Checkout") {
                            showingConfirmation = true
                        }
                        .buttonStyle(.primary)
                        .padding(.horizontal, Theme.horizontalPadding)
                        .padding(.vertical, 12)
                        .background(Theme.background)
                    }
                }
            }
            .screenBackground()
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
