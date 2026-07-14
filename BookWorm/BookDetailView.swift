import SwiftUI
import SafariServices

struct BookDetailView: View {
    @Environment(LibraryStore.self) private var library
    @State private var browserPage: BrowserPage?
    let book: Book

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                coverAndTitle
                readingProgress
                facts

                if let description = nonempty(book.description) {
                    detailSection("About this book") {
                        Text(description)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                }

                if !book.categories.compactMap(nonempty).isEmpty {
                    detailSection("Categories") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(book.categories.compactMap(nonempty), id: \.self) { category in
                                    Text(category)
                                        .font(.subheadline.weight(.medium))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(.secondary.opacity(0.12), in: Capsule())
                                }
                            }
                        }
                    }
                }

                links
            }
            .padding(20)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background)
        .navigationTitle("Book Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    library.toggleSaved(book)
                } label: {
                    Label(
                        library.isSaved(book) ? "Remove from Saved Books" : "Save Book",
                        systemImage: library.isSaved(book) ? "bookmark.fill" : "bookmark"
                    )
                }
            }
        }
        .task(id: book.id) {
            library.recordViewed(book)
        }
        .sheet(item: $browserPage) { page in
            InAppBrowser(url: page.url)
                .ignoresSafeArea()
        }
    }

    private var coverAndTitle: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 24) {
                cover
                title
            }

            VStack(alignment: .leading, spacing: 18) {
                cover
                    .frame(maxWidth: .infinity, alignment: .center)
                title
            }
        }
    }

    private var cover: some View {
        BookCover(
            title: book.title,
            colors: book.coverColors,
            symbol: book.coverSymbol,
            imageURL: book.thumbnailURL,
            cornerRadius: 12
        )
        .frame(width: 180, height: 270)
        .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
        .accessibilityLabel("Cover of \(book.title)")
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(nonempty(book.title) ?? "Untitled Book")
                .font(.system(.largeTitle, design: .serif, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)

            let authors = book.authors.compactMap(nonempty)
            if !authors.isEmpty {
                Text(authors.joined(separator: ", "))
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let averageRating = book.averageRating {
                HStack(spacing: 6) {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.yellow)
                    Text(averageRating.formatted(.number.precision(.fractionLength(1))))
                        .fontWeight(.semibold)
                    if let ratingsCount = book.ratingsCount, ratingsCount > 0 {
                        Text("(\(ratingsCount.formatted()) ratings)")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var readingProgress: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Reading Progress", systemImage: "book.pages")
                    .font(.headline)
                Spacer()
                Text(library.progress(for: book), format: .percent.precision(.fractionLength(0)))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Slider(
                value: Binding(
                    get: { library.progress(for: book) },
                    set: { library.setProgress($0, for: book) }
                ),
                in: 0...1,
                step: 0.05
            )
            .tint(Theme.ring)
            .accessibilityLabel("Reading progress")
            .accessibilityValue(
                Text(library.progress(for: book), format: .percent.precision(.fractionLength(0)))
            )
        }
        .padding(16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var facts: some View {
        let publisher = nonempty(book.publisher)
        let publishedDate = nonempty(book.publishedDate)

        if publisher != nil || publishedDate != nil || book.pageCount != nil {
            VStack(spacing: 0) {
                if let publisher {
                    factRow(label: "Publisher", value: publisher)
                }
                if let publishedDate {
                    Divider()
                    factRow(label: "Published", value: publishedDate)
                }
                if let pageCount = book.pageCount, pageCount > 0 {
                    Divider()
                    factRow(label: "Pages", value: pageCount.formatted())
                }
            }
            .padding(.horizontal, 16)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    @ViewBuilder
    private var links: some View {
        if book.previewURL != nil || book.informationURL != nil {
            VStack(spacing: 12) {
                if let previewURL = book.previewURL {
                    Button {
                        browserPage = BrowserPage(url: previewURL)
                    } label: {
                        Label("Open Preview", systemImage: "book.pages")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }

                if let informationURL = book.informationURL {
                    Button {
                        browserPage = BrowserPage(url: informationURL)
                    } label: {
                        Label("More Information", systemImage: "safari")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .controlSize(.large)
        }
    }

    private func factRow(label: String, value: String) -> some View {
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

    private func nonempty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private struct BrowserPage: Identifiable {
    let id = UUID()
    let url: URL
}

private struct InAppBrowser: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

#Preview {
    NavigationStack {
        BookDetailView(book: Book(
            id: "preview",
            title: "A Book Title",
            authors: ["An Author"],
            description: "A preview of the book detail layout."
        ))
    }
    .environment(LibraryStore())
}
