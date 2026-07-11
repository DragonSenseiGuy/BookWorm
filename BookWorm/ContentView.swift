import SwiftUI

struct ContentView: View {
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
        }
    }
}

struct HomeView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(\.colorScheme) private var colorScheme
    @State private var showReels = false
    @State private var selectedGenre: UUID?
    @State private var catalog = CatalogStore()
    // Preserved across the full-screen reel cover so home returns where it left off.
    @State private var scrollPosition = ScrollPosition(edge: .top)

    var body: some View {
        NavigationStack {
            ZStack {
                backgroundWash

                ScrollView {
                    VStack(alignment: .leading, spacing: 36) {
                        header
                        searchBar
                        continueReadingSection
                        recentlyViewedSection
                        genreSection
                        trendingSection
                        watchSection
                    }
                    .padding(.bottom, 32)
                }
                .scrollPosition($scrollPosition)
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
            VideoFeedView()
        }
    }

    private var backgroundWash: some View {
        Group {
            if colorScheme == .dark {
                Theme.background
            } else {
                TimelineView(.animation) { context in
                    let time = context.date.timeIntervalSinceReferenceDate
                    GeometryReader { geo in
                        Rectangle()
                            .colorEffect(
                                ShaderLibrary.lightBrownWash(
                                    .float2(geo.size),
                                    .float(time)
                                )
                            )
                    }
                }
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - Header

    private var header: some View {
        Text("Bookworm")
            .font(.system(.largeTitle, design: .serif, weight: .bold))
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Search Bar

    private var searchBar: some View {
        NavigationLink {
            SearchResultsView()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                Text("Search books")
                    .foregroundStyle(.primary)
                Spacer()
            }
            .font(.body)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(Theme.searchField, in: Capsule())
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
                                withAnimation(.bouncy) {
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
                                HStack(spacing: 6) {
                                    Image(systemName: genre.symbol)
                                    Text(genre.name)
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(isSelected ? .white : .primary)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 14)
                            }
                            .glassEffect(
                                isSelected
                                    ? .regular.tint(genre.tint).interactive()
                                    : .regular.interactive(),
                                in: .capsule
                            )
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
                .padding(.vertical, 42)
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

    private var watchSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeader("Watch")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(AppContent.reels) { reel in
                        Button { showReels = true } label: {
                            WatchCard(reel: reel)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Watch \(reel.title) by \(reel.author)")
                    }
                }
                .padding(.horizontal, 20)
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
                    ContentUnavailableView(
                        "No Saved Books",
                        systemImage: "bookmark",
                        description: Text("Books you save will appear here.")
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(library.savedBooks) { book in
                                NavigationLink {
                                    BookDetailView(book: book)
                                } label: {
                                    SearchResultRow(book: book)
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("Opens book details")
                            }
                        }
                        .padding(20)
                        .frame(maxWidth: 720)
                        .frame(maxWidth: .infinity)
                    }
                    .background(Theme.background)
                }
            }
            .navigationTitle("Saved Books")
        }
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
            if submittedQuery == nil {
                recommendationList
            } else {
                results
            }
        }
        .background(Theme.background)
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .searchable(text: $searchText, prompt: "Title, author, ISBN, or subject")
        .onChange(of: searchText) { _, newValue in
            if let submittedQuery, newValue != submittedQuery {
                self.submittedQuery = nil
            }
        }
        .onSubmit(of: .search) {
            submit(searchText)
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
                        HStack(spacing: 14) {
                            Image(systemName: "arrow.up.left")
                                .foregroundStyle(.secondary)
                                .frame(width: 24)
                            Text(query)
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                        .padding(.vertical, 14)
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
    @ScaledMetric(relativeTo: .body) private var coverWidth = 72
    @ScaledMetric(relativeTo: .body) private var coverHeight = 108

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
                    .font(.system(.headline, design: .serif, weight: .semibold))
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
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 28))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}

// MARK: - Continue Reading Card

struct ContinueReadingCard: View {
    let activity: ReadingActivity
    @ScaledMetric(relativeTo: .body) private var coverWidth = 54
    @ScaledMetric(relativeTo: .body) private var coverHeight = 80
    @ScaledMetric(relativeTo: .body) private var detailsWidth = 150

    var body: some View {
        HStack(spacing: 12) {
            BookCover(
                title: activity.book.title,
                colors: activity.book.coverColors,
                symbol: activity.book.coverSymbol,
                imageURL: activity.book.thumbnailURL
            )
                .frame(width: coverWidth, height: coverHeight)
                .shadow(color: .black.opacity(0.15), radius: 3, y: 2)

            VStack(alignment: .leading, spacing: 6) {
                Text(activity.book.title)
                    .font(.system(.body, design: .serif, weight: .semibold))
                    .lineLimit(2)
                Text(activity.book.authorText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                ProgressView(value: activity.progress)
                    .tint(Theme.ring)
                Text(activity.progress, format: .percent.precision(.fractionLength(0)))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .frame(width: detailsWidth, alignment: .leading)
        }
        .padding(12)
        .frame(minHeight: coverHeight)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(activity.book.title), \(activity.book.authorText), \(activity.progress.formatted(.percent.precision(.fractionLength(0)))) read")
    }
}

struct LibraryBookCard: View {
    let book: Book
    @ScaledMetric(relativeTo: .body) private var cardWidth = 120

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            BookCover(
                title: book.title,
                colors: book.coverColors,
                symbol: book.coverSymbol,
                imageURL: book.thumbnailURL
            )
            .frame(width: 100, height: 150)
            .shadow(color: .black.opacity(0.15), radius: 4, y: 2)

            Text(book.title)
                .font(.system(.subheadline, design: .serif, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
            Text(book.authorText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: cardWidth, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(book.title), \(book.authorText)")
    }
}

// MARK: - Trending Card

struct TrendingCard: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let book: Book
    @ScaledMetric(relativeTo: .headline) private var cardWidth = 140
    @ScaledMetric(relativeTo: .headline) private var coverWidth = 120
    @ScaledMetric(relativeTo: .headline) private var coverHeight = 180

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
            Text(book.authorText)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(2)
        }
        .frame(width: max(cardWidth, horizontalSizeClass == .regular ? 180 : 0), alignment: .leading)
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
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(LinearGradient(
                colors: [Color(red: 0.95, green: 0.85, blue: 0.8), Color(red: 0.9, green: 0.6, blue: 0.55)],
                startPoint: .top,
                endPoint: .bottom
            ))
            .frame(
                width: max(cardWidth, horizontalSizeClass == .regular ? 180 : 0),
                height: max(cardHeight, horizontalSizeClass == .regular ? 220 : 0)
            )
            .overlay {
                VStack(spacing: 8) {
                    Text(reel.format)
                        .font(.system(.headline, design: .serif, weight: .heavy))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    Text(reel.title)
                        .font(.caption.bold())
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    Spacer()
                    Image(systemName: "play.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.black.opacity(0.7))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.9), in: Circle())
                    Spacer()
                    Text(reel.tagline)
                        .font(.caption2)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                    Text(reel.author)
                        .font(.caption2.bold())
                        .lineLimit(2)
                }
                .foregroundStyle(.black)
                .padding(12)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
    }
}

#Preview {
    ContentView()
        .environment(LibraryStore())
}
