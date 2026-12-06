import SwiftUI
import SafariServices

struct BookDetailView: View {
    @Environment(LibraryStore.self) private var library
    @State private var browserPage: BrowserPage?
    @State private var isDescriptionExpanded = false
    @State private var gutenbergID: Int?
    @State private var isReading = false
    let book: Book

    private var readableBook: Book {
        guard let gutenbergID, book.gutenbergID == nil else { return book }
        return book.withGutenbergID(gutenbergID)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                actions
                readingProgress

                if let description = nonempty(book.description) {
                    section("About") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(description)
                                .font(.subheadline)
                                .foregroundStyle(Theme.textSecondary)
                                .lineSpacing(3)
                                .lineLimit(isDescriptionExpanded ? nil : 6)
                                .fixedSize(horizontal: false, vertical: true)

                            if description.count > 320 {
                                Button(isDescriptionExpanded ? "Show less" : "Show more") {
                                    isDescriptionExpanded.toggle()
                                }
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Theme.textPrimary)
                            }
                        }
                    }
                }

                facts

                let categories = book.categories.compactMap(nonempty)
                if !categories.isEmpty {
                    section("Categories") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(categories, id: \.self) { category in
                                    Pill(title: category)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .readableWidth()
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let informationURL = book.informationURL {
                ToolbarItem(placement: .primaryAction) {
                    Button("More information", systemImage: "safari") {
                        browserPage = BrowserPage(url: informationURL)
                    }
                }
            }
        }
        .task(id: book.id) {
            library.recordViewed(book)
            gutenbergID = await GutenbergService.shared.gutenbergID(for: book)
            if gutenbergID != nil {
                library.recordViewed(readableBook)
            }
        }
        .fullScreenCover(isPresented: $isReading) {
            if let gutenbergID {
                ReaderView(book: readableBook, gutenbergID: gutenbergID)
            }
        }
        .sheet(item: $browserPage) { page in
            InAppBrowser(url: page.url)
                .ignoresSafeArea()
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 18) {
            BookCover(book: book)
                .frame(width: 112, height: 168)
                .accessibilityLabel("Cover of \(book.title)")

            VStack(alignment: .leading, spacing: 6) {
                Text(nonempty(book.title) ?? "Untitled Book")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                let authors = book.authors.compactMap(nonempty)
                if !authors.isEmpty {
                    Text(authors.joined(separator: ", "))
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let averageRating = book.averageRating {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(Theme.accent)
                        Text(averageRating.formatted(.number.precision(.fractionLength(1))))
                            .foregroundStyle(Theme.textPrimary)
                        if let ratingsCount = book.ratingsCount, ratingsCount > 0 {
                            Text("· \(ratingsCount.formatted()) ratings")
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                    .font(.footnote)
                    .padding(.top, 4)
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var actions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { actionButtons(compactSave: true) }
            VStack(spacing: 10) { actionButtons(compactSave: false) }
        }
    }

    @ViewBuilder
    private func actionButtons(compactSave: Bool) -> some View {
        if gutenbergID != nil {
            Button {
                isReading = true
            } label: {
                Label(library.progress(for: book) > 0 ? "Continue reading" : "Read", systemImage: "book")
            }
            .buttonStyle(.primary)

            saveButton
                .buttonStyle(.secondary)
                .fixedSize(horizontal: compactSave, vertical: false)
        } else {
            saveButton
                .buttonStyle(.primary)

            if let previewURL = book.previewURL {
                Button {
                    browserPage = BrowserPage(url: previewURL)
                } label: {
                    Label("Preview", systemImage: "book.pages")
                }
                .buttonStyle(.secondary)
            }
        }
    }

    private var saveButton: some View {
        Button {
            library.toggleSaved(readableBook)
        } label: {
            Label(
                library.isSaved(book) ? "Saved" : "Save",
                systemImage: library.isSaved(book) ? "bookmark.fill" : "bookmark"
            )
        }
        .accessibilityLabel(library.isSaved(book) ? "Remove from Saved" : "Save book")
    }

    private var readingProgress: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Your progress")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(library.progress(for: book), format: .percent.precision(.fractionLength(0)))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
            }

            Slider(
                value: Binding(
                    get: { library.progress(for: book) },
                    set: { library.setProgress($0, for: book) }
                ),
                in: 0...1,
                step: 0.05
            )
            .tint(Theme.accent)
            .accessibilityLabel("Reading progress")
            .accessibilityValue(
                Text(library.progress(for: book), format: .percent.precision(.fractionLength(0)))
            )
        }
        .padding(14)
        .card()
    }

    @ViewBuilder
    private var facts: some View {
        let rows: [(String, String)] = [
            nonempty(book.publisher).map { ("Publisher", $0) },
            nonempty(book.publishedDate).map { ("Published", $0) },
            book.pageCount.flatMap { $0 > 0 ? ("Pages", $0.formatted()) : nil },
            nonempty(book.isbn13).map { ("ISBN", $0) }
        ].compactMap { $0 }

        if !rows.isEmpty {
            section("Details") {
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

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title)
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
