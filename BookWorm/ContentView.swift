import SwiftUI

struct ContentView: View {
    @Environment(AuthenticationStore.self) private var authentication
    @Environment(MarketplaceStore.self) private var marketplace
    @Environment(\.scenePhase) private var scenePhase

    @State private var selection = ContentView.initialTab

    var body: some View {
        TabView(selection: $selection) {
            HomeView()
                .tabItem {
                    Label("Discover", systemImage: "book")
                }
                .tag(0)

            SavedBooksView()
                .tabItem {
                    Label("Saved", systemImage: "bookmark")
                }
                .tag(1)

            AuthenticationGate(title: "Sell", systemImage: "tag") {
                SellView()
            }
                .tabItem {
                    Label("Sell", systemImage: "tag")
                }
                .tag(2)

            AuthenticationGate(title: "Buy", systemImage: "bag") {
                BuyView()
            }
                .tabItem {
                    Label("Buy", systemImage: "bag")
                }
                .tag(3)
        }
        .tint(Theme.textPrimary)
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

extension ContentView {
    static var initialTab: Int {
        #if DEBUG
        UICapture.initialTab
        #else
        0
        #endif
    }
}

// MARK: - Discover

struct HomeView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showReels = false
    @State private var selectedReelID: String?
    @State private var selectedGenre: String?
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
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    VStack(alignment: .leading, spacing: 14) {
                        searchField
                        genrePicker
                    }
                    if selectedGenre == nil {
                        continueReadingSection
                        recentlyViewedSection
                        freeToReadSection
                    }
                    catalogSection
                    watchSection
                }
                .padding(.top, 4)
                .padding(.bottom, 32)
            }
            .scrollPosition($scrollPosition)
            .refreshable {
                await catalog.refresh()
            }
            .screenBackground()
            .navigationTitle("Discover")
        }
        .task {
            #if DEBUG
            if UICapture.screen == "genre" {
                selectedGenre = "Fantasy"
                await catalog.loadGenre("Fantasy")
                return
            }
            #endif
            if catalog.books.isEmpty {
                await catalog.loadHome()
            }
            #if DEBUG
            if UICapture.screen == "discover-bottom" {
                try? await Task.sleep(for: .seconds(2))
                scrollPosition.scrollTo(edge: .bottom)
            }
            #endif
        }
        .onDisappear {
            catalog.cancelRequest()
        }
        .fullScreenCover(isPresented: $showReels) {
            VideoFeedView(initialReelID: selectedReelID)
        }
    }

    // MARK: Search

    private var searchField: some View {
        NavigationLink {
            SearchResultsView()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.textTertiary)
                Text("Title, author, or ISBN")
                    .foregroundStyle(Theme.textTertiary)
                Spacer()
            }
            .fieldStyle()
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Theme.horizontalPadding)
        .accessibilityLabel("Search books")
        .accessibilityHint("Opens book search")
    }

    // MARK: Genres

    private var genrePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                genreButton(title: "All", genre: nil)
                ForEach(AppContent.genres) { genre in
                    genreButton(title: genre.name, genre: genre.name)
                }
            }
            .padding(.horizontal, Theme.horizontalPadding)
        }
    }

    private func genreButton(title: String, genre: String?) -> some View {
        let isSelected = selectedGenre == genre
        return Button {
            guard !isSelected else { return }
            selectedGenre = genre
            Task {
                if let genre {
                    await catalog.loadGenre(genre)
                } else {
                    await catalog.loadHome()
                }
            }
        } label: {
            Pill(title: title, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(genre.map { "\($0) books" } ?? "All books")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Continue Reading

    @ViewBuilder
    private var continueReadingSection: some View {
        if !library.continueReading.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader("Continue reading")

                VStack(spacing: 0) {
                    ForEach(Array(library.continueReading.prefix(2).enumerated()), id: \.element.id) { index, activity in
                        if index > 0 {
                            RowDivider(leading: 76)
                        }
                        NavigationLink {
                            BookDetailView(book: activity.book)
                        } label: {
                            ContinueReadingRow(activity: activity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens book details")
                    }
                }
                .padding(.horizontal, 14)
                .card()
            }
            .padding(.horizontal, Theme.horizontalPadding)
        }
    }

    // MARK: Recently Viewed

    @ViewBuilder
    private var recentlyViewedSection: some View {
        let books = library.recentlyViewed.filter { $0.progress <= 0 || $0.progress >= 1 }.map(\.book)
        if !books.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader("Recently viewed")
                    .padding(.horizontal, Theme.horizontalPadding)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(books) { book in
                            NavigationLink {
                                BookDetailView(book: book)
                            } label: {
                                BookTile(book: book)
                                    .frame(width: 96)
                            }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .combine)
                            .accessibilityHint("Opens book details")
                        }
                    }
                    .padding(.horizontal, Theme.horizontalPadding)
                }
            }
        }
    }

    // MARK: Free to Read

    private var freeToReadSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                SectionHeader("Free to read")
                Text("Public-domain classics you can read in full.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, Theme.horizontalPadding)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(Gutenberg.classics) { book in
                        NavigationLink {
                            BookDetailView(book: book)
                        } label: {
                            BookTile(book: book)
                                .frame(width: 96)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Opens book details")
                    }
                }
                .padding(.horizontal, Theme.horizontalPadding)
            }
        }
    }

    // MARK: Catalog

    private var catalogSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: selectedGenre ?? "Popular now") {
                if catalog.isLoading && !catalog.books.isEmpty {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            if let errorMessage = catalog.errorMessage {
                StatusMessage(
                    symbol: "wifi.exclamationmark",
                    title: "Couldn’t load books",
                    message: errorMessage,
                    actionTitle: "Try again"
                ) {
                    Task { await catalog.refresh() }
                }
            } else if catalog.isLoading && catalog.books.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 240)
            } else if catalog.books.isEmpty {
                StatusMessage(
                    symbol: "books.vertical",
                    title: "No books found",
                    message: "Try a different genre."
                )
            } else {
                LazyVGrid(
                    columns: Theme.coverGridColumns(for: dynamicTypeSize),
                    alignment: .leading,
                    spacing: 24
                ) {
                    ForEach(catalog.books) { book in
                        NavigationLink {
                            BookDetailView(book: book)
                        } label: {
                            BookTile(book: book)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Opens book details")
                    }
                }
                .opacity(catalog.isLoading ? 0.5 : 1)
            }
        }
        .padding(.horizontal, Theme.horizontalPadding)
    }

    // MARK: Watch

    @ViewBuilder
    private var watchSection: some View {
        if !bundledReels.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader("Watch")
                    .padding(.horizontal, Theme.horizontalPadding)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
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
                    .padding(.horizontal, Theme.horizontalPadding)
                }
            }
        }
    }
}

// MARK: - Saved

struct SavedBooksView: View {
    @Environment(LibraryStore.self) private var library

    var body: some View {
        NavigationStack {
            Group {
                if library.savedBooks.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "bookmark")
                            .font(.title2)
                            .foregroundStyle(Theme.textTertiary)
                            .padding(.bottom, 4)
                        Text("No saved books")
                            .font(.headline)
                            .foregroundStyle(Theme.textPrimary)
                        Text("Books you save show up here.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                        NavigationLink("Browse books") {
                            SearchResultsView()
                        }
                        .buttonStyle(.primary)
                        .fixedSize()
                        .padding(.top, 10)
                    }
                    .padding(Theme.horizontalPadding)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(library.savedBooks.enumerated()), id: \.element.id) { index, book in
                                if index > 0 {
                                    RowDivider(leading: 62)
                                }
                                NavigationLink {
                                    BookDetailView(book: book)
                                } label: {
                                    BookRow(book: book, detail: progressText(for: book)) {
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(Theme.textTertiary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("Opens book details")
                            }
                        }
                        .padding(.horizontal, Theme.horizontalPadding)
                        .readableWidth(alignment: .leading)
                    }
                }
            }
            .screenBackground()
            .navigationTitle("Saved")
        }
    }

    private func progressText(for book: Book) -> String? {
        let progress = library.progress(for: book)
        guard progress > 0 else { return nil }
        return progress >= 1
            ? "Finished"
            : "\(progress.formatted(.percent.precision(.fractionLength(0)))) read"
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
            Group {
                if submittedQuery == nil {
                    recommendationList
                } else {
                    results
                }
            }
            .padding(.horizontal, Theme.horizontalPadding)
            .padding(.vertical, 12)
            .readableWidth(alignment: .leading)
        }
        .screenBackground()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Title, author, ISBN, or subject"
        )
        .onChange(of: searchText) { _, newValue in
            if let submittedQuery, newValue != submittedQuery {
                self.submittedQuery = nil
            }
        }
        .onSubmit(of: .search) {
            submit(searchText)
        }
        #if DEBUG
        .task {
            if UICapture.screen == "search-results" { submit("dune") }
        }
        #endif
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
        VStack(alignment: .leading, spacing: 4) {
            Text(searchText.isEmpty ? "Suggested" : "Suggestions")
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.textTertiary)
                .padding(.bottom, 4)

            if recommendations.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
            } else if let errorMessage = recommendations.errorMessage {
                StatusMessage(
                    symbol: "wifi.exclamationmark",
                    title: "Couldn’t load suggestions",
                    message: errorMessage,
                    actionTitle: "Try again"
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
                Text("No suggestions. Press Search to look for this exact phrase.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.vertical, 16)
            } else {
                ForEach(Array(recommendedSearches.enumerated()), id: \.element) { index, query in
                    if index > 0 {
                        RowDivider(leading: 30)
                    }
                    Button {
                        searchText = query
                        submit(query)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "magnifyingglass")
                                .font(.footnote)
                                .foregroundStyle(Theme.textTertiary)
                                .frame(width: 18)
                            Text(query)
                                .font(.subheadline)
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "arrow.up.left")
                                .font(.caption)
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .padding(.vertical, 13)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var results: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if let submittedQuery {
                Text("Results for “\(submittedQuery)”")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.bottom, 8)
                    .accessibilityAddTraits(.isHeader)
            }

            if catalog.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 48)
            } else if let errorMessage = catalog.errorMessage {
                StatusMessage(
                    symbol: "wifi.exclamationmark",
                    title: "Couldn’t search",
                    message: errorMessage,
                    actionTitle: "Try again"
                ) {
                    submit(submittedQuery ?? searchText)
                }
            } else if catalog.books.isEmpty {
                StatusMessage(
                    symbol: "magnifyingglass",
                    title: "No results",
                    message: "Check the spelling or try a different title, author, or subject."
                )
            } else {
                ForEach(Array(catalog.books.enumerated()), id: \.element.id) { index, book in
                    if index > 0 {
                        RowDivider(leading: 62)
                    }
                    NavigationLink {
                        BookDetailView(book: book)
                    } label: {
                        BookRow(book: book, detail: book.publishedDate.map(publicationYear))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens book details")
                }
            }
        }
    }

    private func submit(_ value: String) {
        let query = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchText = query
        submittedQuery = query
        Task { await catalog.search(for: query) }
    }
}

func publicationYear(_ date: String) -> String {
    String(date.prefix(4))
}

// MARK: - Continue Reading Row

struct ContinueReadingRow: View {
    let activity: ReadingActivity
    @ScaledMetric(relativeTo: .body) private var coverWidth = 48

    var body: some View {
        HStack(spacing: 14) {
            BookCover(book: activity.book)
                .frame(width: coverWidth, height: coverWidth * 1.5)

            VStack(alignment: .leading, spacing: 3) {
                Text(activity.book.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(activity.book.authorText)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                HStack(spacing: 10) {
                    ReadingProgressBar(value: activity.progress)
                    Text(activity.progress, format: .percent.precision(.fractionLength(0)))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.top, 6)
            }
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(activity.book.title), \(activity.book.authorText), \(activity.progress.formatted(.percent.precision(.fractionLength(0)))) read")
    }
}

// MARK: - Watch Card

struct WatchCard: View {
    let reel: Reel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LifeExperimentCover(showTitle: false)
                .aspectRatio(2 / 3, contentMode: .fit)
                .overlay {
                    Image(systemName: "play.fill")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 36, height: 36)
                        .background(.black.opacity(0.6), in: Circle())
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.coverRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.coverRadius, style: .continuous)
                        .strokeBorder(Theme.border, lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(reel.format)
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                Text(reel.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
            }
        }
        .frame(width: 120, alignment: .leading)
    }
}

#Preview {
    ContentView()
        .environment(LibraryStore())
}
