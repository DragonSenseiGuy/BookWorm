import SwiftUI
import SafariServices

struct BookDetailView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var browserPage: BrowserPage?
    let book: Book

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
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
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .foregroundStyle(Theme.accent)
                                        .background(Theme.accent.opacity(0.08), in: Capsule())
                                        .overlay {
                                            Capsule().stroke(Theme.accent.opacity(0.22), lineWidth: 1)
                                        }
                                }
                            }
                        }
                    }
                }

                links
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 112)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
        .scrollEdgeEffectStyle(.hard, for: .bottom)
        .background(Theme.background)
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task(id: book.id) {
            library.recordViewed(book)
        }
        .sheet(item: $browserPage) { page in
            InAppBrowser(url: page.url)
                .ignoresSafeArea()
        }
    }

    private var coverAndTitle: some View {
        HStack(alignment: .bottom, spacing: horizontalSizeClass == .regular ? 28 : 20) {
            cover
            title
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cover: some View {
        BookCover(
            title: book.title,
            colors: book.coverColors,
            symbol: book.coverSymbol,
            imageURL: book.thumbnailURL,
            cornerRadius: 12
        )
        .frame(
            width: horizontalSizeClass == .regular ? 160 : 116,
            height: horizontalSizeClass == .regular ? 240 : 174
        )
        .shadow(color: .black.opacity(0.24), radius: 12, y: 7)
        .accessibilityLabel("Cover of \(book.title)")
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let category = book.categories.compactMap(nonempty).first {
                Text(category.uppercased())
                    .font(.caption2.weight(.black))
                    .tracking(1.2)
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
            }

            Text(nonempty(book.title) ?? "Untitled Book")
                .font(.system(.title, design: .serif, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)

            let authors = book.authors.compactMap(nonempty)
            if !authors.isEmpty {
                Text(authors.joined(separator: ", ").uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let averageRating = book.averageRating {
                HStack(spacing: 5) {
                    Image(systemName: "star.fill")
                        .foregroundStyle(Theme.accent)
                    Text(averageRating.formatted(.number.precision(.fractionLength(1))))
                        .fontWeight(.bold)
                    if let ratingsCount = book.ratingsCount, ratingsCount > 0 {
                        Text("\(ratingsCount.formatted()) ratings")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Theme.surface, in: Capsule())
                .overlay {
                    Capsule().stroke(Theme.hairline, lineWidth: 1)
                }
                .accessibilityElement(children: .combine)
            }

            Button {
                library.toggleSaved(book)
            } label: {
                Label(
                    library.isSaved(book) ? "Saved" : "Save Book",
                    systemImage: library.isSaved(book) ? "bookmark.fill" : "bookmark"
                )
                .font(.caption.weight(.bold))
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(library.isSaved(book) ? Theme.accent : Theme.inkSurface, in: Capsule())
                .overlay {
                    Capsule().stroke(Theme.hairline, lineWidth: 1)
                }
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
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
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        }
    }

    @ViewBuilder
    private var facts: some View {
        let publisher = nonempty(book.publisher)
        let publishedDate = nonempty(book.publishedDate)

        let rows = [
            publisher.map { ("Publisher", $0) },
            publishedDate.map { ("Published", $0) },
            book.pageCount.flatMap { $0 > 0 ? ("Pages", $0.formatted()) : nil }
        ].compactMap { $0 }

        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 {
                        Divider()
                    }
                    factRow(label: row.0, value: row.1)
                }
            }
            .padding(.horizontal, 16)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            }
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
                    .buttonStyle(.ink)
                }

                if let informationURL = book.informationURL {
                    Button {
                        browserPage = BrowserPage(url: informationURL)
                    } label: {
                        Label("More Information", systemImage: "safari")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.editorialOutline)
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
        .padding(.vertical, 11)
    }

    private func detailSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(.title2, design: .serif, weight: .bold))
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
