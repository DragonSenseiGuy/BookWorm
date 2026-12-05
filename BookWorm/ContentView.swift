import SwiftUI

struct ContentView: View {
    @Environment(AuthenticationStore.self) private var authentication
    @Environment(MarketplaceStore.self) private var marketplace
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            HomeView()
                .tabItem {
                    Label("Home", systemImage: "house")
                }

            SavedBooksView()
                .tabItem {
                    Label("Saved", systemImage: "bookmark")
                }

            AuthenticationGate(title: "Sell", systemImage: "tag") {
                SellView()
            }
                .tabItem {
                    Label("Sell", systemImage: "tag")
                }

            AuthenticationGate(title: "Buy", systemImage: "storefront") {
                BuyView()
            }
                .tabItem {
                    Label("Buy", systemImage: "storefront")
                }
        }
        .tint(Theme.accent)
        .onChange(of: authentication.userID, initial: true) { _, newUserID in
            marketplace.prepare(for: newUserID)
        }
        .task(id: authentication.userID) {
            guard let userID = authentication.userID else { return }
            marketplace.prepare(for: userID)
            marketplace.startRealtime(for: userID)
        }
        .onChange(of: authentication.userID) { oldUserID, newUserID in
            if oldUserID != nil, newUserID == nil {
                marketplace.clearUserSpecificState()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active, let userID = authentication.userID else { return }
            Task { await marketplace.refreshWhenActive(for: userID) }
        }
    }
}

struct HomeView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showReels = false
    @State private var selectedReelID: String?
    @State private var selectedGenre: UUID?
    @State private var catalog = CatalogStore()
    // Preserved across the full-screen reel cover so home returns where it left off.
    @State private var scrollPosition = ScrollPosition(edge: .top)

    private var bundledReels: [Reel] {
        AppContent.reels.filter { reel in
            let resource = reel.videoFilename as NSString
            let name = resource.deletingPathExtension
            let fileExtension = resource.pathExtension
            return Bundle.main.url(
                forResource: name,
                withExtension: fileExtension,
                subdirectory: "Videos"
            ) != nil || Bundle.main.url(forResource: name, withExtension: fileExtension) != nil
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                backgroundWash

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        searchBar
                        continueReadingSection
                        recentlyViewedSection
                        genreSection
                        trendingSection
                        watchSection
                    }
                    .padding(.bottom, 112)
                    .frame(maxWidth: 760)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.always)
                .scrollPosition($scrollPosition)
                .scrollEdgeEffectStyle(.hard, for: .bottom)
                .refreshable {
                    await catalog.refresh()
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .task {
            if catalog.books.isEmpty {
                await catalog.loadHome()
            }
        }
        .onDisappear {
            catalog.cancelRequest()
        }
        .fullScreenCover(isPresented: $showReels) {
            VideoFeedView(initialReelID: selectedReelID)
        }
    }

    private var backgroundWash: some View {
        Group {
            if colorScheme == .dark {
                Theme.background
            } else {
                LinearGradient(
                    colors: [Theme.warmPaper, Theme.warmHighlight.opacity(0.75), Theme.warmPaper],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 8, height: 8)
                Text("BOOKWORM")
                    .font(.caption.weight(.black))
                    .tracking(2.2)
                    .foregroundStyle(.primary)
            }

            Text("Your next")
                .font(.system(size: 36, weight: .bold, design: .serif))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("obsession")
                .font(.system(size: 36, weight: .bold, design: .serif))
                .italic()
                .foregroundStyle(Theme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text("A sharper way to discover, save, and return to books.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.top, 2)
        }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 2)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Search Bar

    private var searchBar: some View {
        NavigationLink {
            SearchResultsView()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.accent)
                Text("Search books")
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "arrow.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .font(.subheadline)
            .padding(.horizontal, 17)
            .padding(.vertical, 10)
            .background(Theme.searchField, in: Capsule())
            .overlay {
                Capsule().stroke(Theme.hairline, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .accessibilityHint("Opens book search")
    }

    // MARK: - Genre Chips

    private var genreSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Browse by Genre")

            ScrollView(.horizontal, showsIndicators: false) {
                GlassEffectContainer(spacing: 10) {
                    HStack(spacing: 10) {
                        ForEach(AppContent.genres) { genre in
                            let isSelected = selectedGenre == genre.id
                            Button {
                                withAnimation(reduceMotion ? nil : .bouncy) {
                                    selectedGenre = isSelected ? nil : genre.id
                                }
                                Task {
                                    if isSelected {
                                        await catalog.loadHome()
                                    } else {
                                        await catalog.loadGenre(genre.name)
                                    }
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: genre.symbol)
                                        .font(.caption.weight(.bold))
                                    Text(genre.name)
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(isSelected ? .white : .primary)
                                .padding(.horizontal, 17)
                                .padding(.vertical, 9)
                                .background(isSelected ? Theme.accent : Theme.surface, in: Capsule())
                                .overlay {
                                    Capsule().stroke(isSelected ? Theme.accent : Theme.hairline, lineWidth: 1)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(genre.name) books")
                            .accessibilityValue(isSelected ? "Selected" : "Not selected")
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
    }

    // MARK: - Continue Reading

    @ViewBuilder
    private var continueReadingSection: some View {
        if !library.continueReading.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                sectionHeader("Continue Reading")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(library.continueReading) { activity in
                            NavigationLink {
                                BookDetailView(book: activity.book)
                            } label: {
                                ContinueReadingCard(activity: activity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens book details")
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
    }

    @ViewBuilder
    private var recentlyViewedSection: some View {
        if !library.recentlyViewed.isEmpty {
            bookShelf(
                title: "Recently Viewed",
                books: library.recentlyViewed.map(\.book)
            )
        }
    }

    private func bookShelf(title: String, books: [Book]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(title)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(books) { book in
                        NavigationLink {
                            BookDetailView(book: book)
                        } label: {
                            LibraryBookCard(book: book)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens book details")
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(.title2, design: .serif, weight: .bold))
            .padding(.horizontal, 20)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Trending Books

    private var trendingSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Text(catalog.sectionTitle)
                    .font(.system(.title2, design: .serif, weight: .bold))
                    .accessibilityAddTraits(.isHeader)

                if catalog.isLoading && !catalog.books.isEmpty {
                    ProgressView()
                        .controlSize(.small)
                }

                Spacer()
            }
            .padding(.horizontal, 20)

            if let errorMessage = catalog.errorMessage {
                CatalogMessage(
                    symbol: "wifi.exclamationmark",
                    title: "Unable to Load Books",
                    message: errorMessage,
                    actionTitle: "Try Again"
                ) {
                    Task { await catalog.refresh() }
                }
                .padding(.horizontal, 20)
            }

            if catalog.isLoading && catalog.books.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Loading books…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: 220)
            } else if catalog.books.isEmpty && catalog.errorMessage == nil {
                CatalogMessage(
                    symbol: "books.vertical",
                    title: "No Books Found",
                    message: "Try another search or choose a different genre."
                )
                .padding(.horizontal, 20)
            } else if !catalog.books.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 20) {
                        ForEach(catalog.books) { book in
                            NavigationLink {
                                BookDetailView(book: book)
                            } label: {
                                TrendingCard(book: book)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens book details")
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
    }

    // MARK: - Watch

    @ViewBuilder
    private var watchSection: some View {
        if !bundledReels.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                sectionHeader("Watch")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(bundledReels) { reel in
                            Button {
                                selectedReelID = reel.id
                                showReels = true
                            } label: {
                                WatchCard(reel: reel)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Watch \(reel.format), \(reel.title) by \(reel.author)")
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
    }
}

// MARK: - Saved Books

struct SavedBooksView: View {
    @Environment(LibraryStore.self) private var library

    var body: some View {
        NavigationStack {
            Group {
                if library.savedBooks.isEmpty {
                    VStack(spacing: 14) {
                        Spacer(minLength: 80)
                        Image(systemName: "books.vertical")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 58, height: 58)
                            .background(Theme.accent, in: Circle())
                        Text("Build your library")
                            .font(.system(.title2, design: .serif, weight: .bold))
                        Text("Save books you want to read and they’ll stay close at hand.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        NavigationLink("Find Books") {
                            SearchResultsView()
                        }
                        .buttonStyle(.ink)
                        .frame(maxWidth: 190)
                        .padding(.top, 8)
                        Spacer()
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.background)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            Text("\(library.savedBooks.count) BOOKS ON YOUR SHELF")
                                .font(.caption.weight(.black))
                                .tracking(1.4)
                                .foregroundStyle(Theme.accent)

                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 140, maximum: 210), spacing: 18)],
                                spacing: 22
                            ) {
                                ForEach(library.savedBooks) { book in
                                    NavigationLink {
                                        BookDetailView(book: book)
                                    } label: {
                                        SavedBookGridCard(book: book)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityHint("Opens book details")
                                }
                            }
                        }
                        .padding(20)
                        .frame(maxWidth: 760, alignment: .leading)
                        .frame(maxWidth: .infinity)
                    }
                    .scrollEdgeEffectStyle(.hard, for: .bottom)
                    .background(Theme.background)
                }
            }
            .navigationTitle("Saved Books")
        }
    }
}

private struct SavedBookGridCard: View {
    @Environment(LibraryStore.self) private var library
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            BookCover(
                title: book.title,
                colors: book.coverColors,
                symbol: book.coverSymbol,
                imageURL: book.thumbnailURL
            )
            .aspectRatio(2 / 3, contentMode: .fit)
            .shadow(color: .black.opacity(0.18), radius: 7, y: 4)

            Text(book.title)
                .font(.system(.subheadline, design: .serif, weight: .bold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(book.authorText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            let progress = library.progress(for: book)
            if progress > 0 {
                HStack(spacing: 7) {
                    ProgressView(value: progress)
                        .tint(Theme.accent)
                    Text(progress, format: .percent.precision(.fractionLength(0)))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(book.title), \(book.authorText)")
    }
}

// MARK: - Search

struct SearchResultsView: View {
    @State private var searchText = ""
    @State private var submittedQuery: String?
    @State private var catalog = CatalogStore()
    @State private var recommendations = CatalogStore()

    private var recommendedSearches: [String] {
        recommendations.books.reduce(into: []) { titles, book in
            guard !titles.contains(book.title) else { return }
            titles.append(book.title)
        }
        .prefix(8)
        .map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                searchField

                if submittedQuery == nil {
                    recommendationList
                } else {
                    results
                }
            }
        }
        .scrollEdgeEffectStyle(.hard, for: .bottom)
        .background(Theme.background)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onChange(of: searchText) { _, newValue in
            if let submittedQuery, newValue != submittedQuery {
                self.submittedQuery = nil
            }
        }
        .task(id: searchText) {
            guard submittedQuery == nil else { return }

            do {
                try await Task.sleep(for: .milliseconds(350))
                try Task.checkCancellation()
                let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                if query.isEmpty {
                    await recommendations.loadHome()
                } else {
                    await recommendations.search(for: query)
                }
            } catch is CancellationError {
                return
            } catch {
                return
            }
        }
        .onDisappear {
            catalog.cancelRequest()
            recommendations.cancelRequest()
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Theme.accent)

            TextField("Title, author, ISBN, or subject", text: $searchText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit {
                    submit(searchText)
                }

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    submittedQuery = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.searchField, in: Capsule())
        .overlay {
            Capsule().stroke(Theme.hairline, lineWidth: 1)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var recommendationList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(searchText.isEmpty ? "Recommended searches" : "Suggestions")
                .font(.system(.title2, design: .serif, weight: .bold))
                .padding(.bottom, 12)

            if recommendations.isLoading {
                ProgressView("Finding recommendations…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
            } else if let errorMessage = recommendations.errorMessage {
                CatalogMessage(
                    symbol: "wifi.exclamationmark",
                    title: "Unable to Load Recommendations",
                    message: errorMessage,
                    actionTitle: "Try Again"
                ) {
                    Task {
                        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                        if query.isEmpty {
                            await recommendations.loadHome()
                        } else {
                            await recommendations.search(for: query)
                        }
                    }
                }
            } else if recommendedSearches.isEmpty {
                Text("No suggestions found. Press Search to look for this exact phrase.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 20)
            }

            if !recommendations.isLoading && recommendations.errorMessage == nil {
                ForEach(Array(recommendedSearches.enumerated()), id: \.element) { index, query in
                    Button {
                        searchText = query
                        submit(query)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "magnifyingglass")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 28, height: 28)
                                .background(Theme.accent.opacity(0.10), in: Circle())
                            Text(query)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                        .padding(.vertical, 13)
                    }
                    .buttonStyle(.plain)

                    if index < recommendedSearches.count - 1 {
                        Divider().padding(.leading, 38)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: 720, alignment: .leading)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var results: some View {
        LazyVStack(spacing: 16) {
            if let submittedQuery {
                Text("Results for “\(submittedQuery)”")
                    .font(.system(.title2, design: .serif, weight: .bold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
            }

            if catalog.isLoading {
                ProgressView("Searching books…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 48)
            } else if let errorMessage = catalog.errorMessage {
                CatalogMessage(
                    symbol: "wifi.exclamationmark",
                    title: "Unable to Search",
                    message: errorMessage,
                    actionTitle: "Try Again"
                ) {
                    submit(submittedQuery ?? searchText)
                }
            } else if catalog.books.isEmpty {
                CatalogMessage(
                    symbol: "books.vertical",
                    title: "No Books Found",
                    message: "Check the spelling or try a different title, author, or subject."
                )
            } else {
                ForEach(catalog.books) { book in
                    NavigationLink {
                        BookDetailView(book: book)
                    } label: {
                        SearchResultRow(book: book)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens book details")
                }
            }
        }
        .padding(20)
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
    }

    private func submit(_ value: String) {
        let query = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchText = query
        submittedQuery = query
        Task { await catalog.search(for: query) }
    }
}

struct SearchResultRow: View {
    let book: Book
    @ScaledMetric(relativeTo: .body) private var coverWidth = 64
    @ScaledMetric(relativeTo: .body) private var coverHeight = 96

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            BookCover(
                title: book.title,
                colors: book.coverColors,
                symbol: book.coverSymbol,
                imageURL: book.thumbnailURL
            )
            .frame(width: coverWidth, height: coverHeight)
            .shadow(color: .black.opacity(0.12), radius: 3, y: 2)

            VStack(alignment: .leading, spacing: 6) {
                Text(book.title)
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .foregroundStyle(.primary)
                Text(book.authorText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                if let publishedDate = book.publishedDate, !publishedDate.isEmpty {
                    Text(publishedDate)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
        }
        .padding(13)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(book.title), \(book.authorText)")
    }
}

// MARK: - Catalog State

struct CatalogMessage: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(Theme.accent, in: Circle())
            Text(title)
                .font(.system(.headline, design: .serif, weight: .bold))
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.ink)
                    .frame(maxWidth: 190)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        }
    }
}

// MARK: - Continue Reading Card

struct ContinueReadingCard: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let activity: ReadingActivity
    @ScaledMetric(relativeTo: .body) private var coverWidth = 52
    @ScaledMetric(relativeTo: .body) private var coverHeight = 78
    @ScaledMetric(relativeTo: .body) private var detailsWidth = 158

    var body: some View {
        HStack(spacing: 12) {
            BookCover(
                title: activity.book.title,
                colors: activity.book.coverColors,
                symbol: activity.book.coverSymbol,
                imageURL: activity.book.thumbnailURL,
                showsTitle: false
            )
                .frame(width: coverWidth, height: coverHeight)
                .shadow(color: .black.opacity(0.15), radius: 3, y: 2)

            VStack(alignment: .leading, spacing: 5) {
                Text(activity.book.title)
                    .font(.system(.body, design: .serif, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(activity.book.authorText.uppercased())
                    .font(.caption2.weight(.semibold))
                    .tracking(0.5)
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    ProgressView(value: activity.progress)
                        .tint(Theme.ring)
                    Text(activity.progress, format: .percent.precision(.fractionLength(0)))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, alignment: .trailing)
                }
            }
            .frame(width: max(detailsWidth, horizontalSizeClass == .regular ? 210 : 0), alignment: .leading)
        }
        .padding(12)
        .frame(minHeight: coverHeight)
        .background(Theme.inkSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(activity.book.title), \(activity.book.authorText), \(activity.progress.formatted(.percent.precision(.fractionLength(0)))) read")
    }
}

struct LibraryBookCard: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let book: Book
    @ScaledMetric(relativeTo: .body) private var cardWidth = 104
    @ScaledMetric(relativeTo: .subheadline) private var coverWidth = 92
    @ScaledMetric(relativeTo: .subheadline) private var coverHeight = 138
    @ScaledMetric(relativeTo: .subheadline) private var titleHeight = 38

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            BookCover(
                title: book.title,
                colors: book.coverColors,
                symbol: book.coverSymbol,
                imageURL: book.thumbnailURL
            )
            .frame(
                width: max(coverWidth, horizontalSizeClass == .regular ? 116 : 0),
                height: max(coverHeight, horizontalSizeClass == .regular ? 174 : 0)
            )
            .shadow(color: .black.opacity(0.18), radius: 5, y: 3)

            Text(book.title)
                .font(.system(.subheadline, design: .serif, weight: .bold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(
                    width: max(coverWidth, horizontalSizeClass == .regular ? 116 : 0),
                    height: titleHeight,
                    alignment: .topLeading
                )
            Text(book.authorText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: max(cardWidth, horizontalSizeClass == .regular ? 132 : 0), alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(book.title), \(book.authorText)")
    }
}

// MARK: - Trending Card

struct TrendingCard: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let book: Book
    @ScaledMetric(relativeTo: .headline) private var cardWidth = 132
    @ScaledMetric(relativeTo: .headline) private var coverWidth = 112
    @ScaledMetric(relativeTo: .headline) private var coverHeight = 168

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            BookCover(
                title: book.title,
                colors: book.coverColors,
                symbol: book.coverSymbol,
                imageURL: book.thumbnailURL
            )
                .frame(
                    width: max(coverWidth, horizontalSizeClass == .regular ? 150 : 0),
                    height: max(coverHeight, horizontalSizeClass == .regular ? 225 : 0)
                )
                .shadow(color: .black.opacity(0.15), radius: 4, y: 2)

            Text(book.title)
                .font(.system(.headline, design: .serif, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
            Text(book.authorText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .frame(width: max(cardWidth, horizontalSizeClass == .regular ? 170 : 0), alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(book.title), \(book.authorText)")
    }
}

// MARK: - Watch Card

struct WatchCard: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let reel: Reel
    @ScaledMetric(relativeTo: .headline) private var cardWidth = 140
    @ScaledMetric(relativeTo: .headline) private var cardHeight = 180

    var body: some View {
        ZStack {
            LifeExperimentCover(showTitle: false)

            LinearGradient(
                colors: [.black.opacity(0.05), .black.opacity(0.15), .black.opacity(0.78)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 8) {
                Text(reel.format.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())

                Spacer()

                Image(systemName: "play.fill")
                    .font(.headline.weight(.bold))
                    .frame(width: 44, height: 44)
                    .background(.white, in: Circle())
                    .foregroundStyle(.black)

                Text(reel.title)
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .lineLimit(2)
                Text(reel.tagline)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(12)
        }
            .frame(
                width: max(cardWidth, horizontalSizeClass == .regular ? 180 : 0),
                height: max(cardHeight, horizontalSizeClass == .regular ? 220 : 0)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(.white.opacity(0.22), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.16), radius: 6, y: 3)
    }
}

#Preview {
    ContentView()
        .environment(LibraryStore())
}
