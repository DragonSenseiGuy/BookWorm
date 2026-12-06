import SwiftUI

struct ReaderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(LibraryStore.self) private var library
    @AppStorage("reader.fontSize") private var fontSize = 19.0
    @AppStorage("reader.serif") private var usesSerif = true
    @ScaledMetric(relativeTo: .body) private var textScale = 1.0

    let book: Book
    let gutenbergID: Int

    @State private var chapters: [ReaderChapter] = []
    @State private var errorMessage: String?
    @State private var chapterIndex = 0
    @State private var paragraphID: Int?
    @State private var showingContents = false
    @State private var pendingRestore: Int?

    var body: some View {
        NavigationStack {
            Group {
                if let errorMessage {
                    StatusMessage(
                        symbol: "wifi.exclamationmark",
                        title: "Couldn’t open book",
                        message: errorMessage,
                        actionTitle: "Try again"
                    ) {
                        Task { await load() }
                    }
                    .padding(Theme.horizontalPadding)
                    .readableWidth()
                    .frame(maxHeight: .infinity, alignment: .top)
                } else if chapters.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    chapterView
                }
            }
            .screenBackground()
            .navigationTitle(book.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .sheet(isPresented: $showingContents) { contents }
        }
        .task {
            await load()
            #if DEBUG
            if UICapture.screen == "contents" { showingContents = true }
            #endif
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { savePosition() }
        }
        .onDisappear { savePosition() }
    }

    // MARK: Chapter

    private var chapterView: some View {
        let chapter = chapters[chapterIndex]
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: textSize * 0.9) {
                    Text(chapter.title)
                        .font(.system(size: textSize * 1.3, weight: .semibold, design: textDesign))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.top, 12)
                        .padding(.bottom, textSize * 0.5)
                        .accessibilityAddTraits(.isHeader)

                    ForEach(Array(chapter.paragraphs.enumerated()), id: \.offset) { index, paragraph in
                        Text(paragraph)
                            .font(.system(size: textSize, design: textDesign))
                            .foregroundStyle(Theme.textPrimary.opacity(0.9))
                            .lineSpacing(textSize * 0.4)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                            .id(index)
                    }

                    chapterNavigation
                        .padding(.top, 24)
                }
                .scrollTargetLayout()
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
                .readableWidth(640)
            }
            .onScrollTargetVisibilityChange(idType: Int.self, threshold: 0.01) { visible in
                guard let top = visible.min() else { return }
                paragraphID = top
                savePosition()
            }
            .task(id: chapterIndex) {
                guard let target = pendingRestore else { return }
                pendingRestore = nil
                await Task.yield()
                proxy.scrollTo(target, anchor: .top)
                paragraphID = target
            }
        }
        .id(chapterIndex)
    }

    private var chapterNavigation: some View {
        HStack(spacing: 10) {
            if chapterIndex > 0 {
                Button("Previous") { go(to: chapterIndex - 1) }
                    .buttonStyle(.secondary)
            }
            if chapterIndex < chapters.count - 1 {
                Button("Next chapter") { go(to: chapterIndex + 1) }
                    .buttonStyle(.primary)
            } else {
                Button("Finish book") {
                    library.setProgress(1, for: book)
                    dismiss()
                }
                .buttonStyle(.primary)
            }
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Done") { dismiss() }
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                Button("Larger text", systemImage: "textformat.size.larger") {
                    fontSize = min(fontSize + 2, 32)
                }
                .disabled(fontSize >= 32)
                Button("Smaller text", systemImage: "textformat.size.smaller") {
                    fontSize = max(fontSize - 2, 13)
                }
                .disabled(fontSize <= 13)
                Picker("Font", selection: $usesSerif) {
                    Text("Serif").tag(true)
                    Text("Sans serif").tag(false)
                }
            } label: {
                Label("Text settings", systemImage: "textformat.size")
            }

            Button("Contents", systemImage: "list.bullet") {
                showingContents = true
            }
            .disabled(chapters.isEmpty)
        }
    }

    private var contents: some View {
        NavigationStack {
            List(chapters) { chapter in
                Button {
                    showingContents = false
                    go(to: chapter.id)
                } label: {
                    HStack {
                        Text(chapter.title)
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        if chapter.id == chapterIndex {
                            Image(systemName: "checkmark")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .contentMargins(.top, 8, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Contents")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showingContents = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: State

    private var textDesign: Font.Design { usesSerif ? .serif : .default }
    private var textSize: Double { min(fontSize * textScale, 60) }

    private func load() async {
        errorMessage = nil
        do {
            let loaded = try await GutenbergService.shared.chapters(for: gutenbergID)
            let saved = library.progress(for: book)
            var hasBookmark = false
            if let position = library.readerPosition(for: book), position.chapter < loaded.count {
                hasBookmark = true
                chapterIndex = position.chapter
                pendingRestore = position.paragraph > 0 ? position.paragraph : nil
            } else {
                let first = loaded.count > 1 && loaded[0].title == GutenbergService.frontMatterTitle ? 1 : 0
                // No bookmark yet: start near the progress set on the detail page.
                let approximate = saved < 1 ? Int(saved * Double(loaded.count)) : 0
                chapterIndex = min(max(first, approximate), max(loaded.count - 1, 0))
            }
            chapters = loaded
            // Opening must not replace progress set with the slider; only a bookmark or a first read sets it.
            if saved == 0 || (hasBookmark && saved < chapterProgress) {
                recordProgress()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func go(to index: Int) {
        guard chapters.indices.contains(index) else { return }
        chapterIndex = index
        paragraphID = 0
        recordProgress()
        savePosition()
    }

    private var chapterProgress: Double {
        guard !chapters.isEmpty else { return 0 }
        return min(Double(chapterIndex + 1) / Double(chapters.count), 0.99)
    }

    private func recordProgress() {
        guard !chapters.isEmpty else { return }
        let progress = chapterProgress
        if library.progress(for: book) < 1 || chapterIndex < chapters.count - 1 {
            library.setProgress(progress, for: book)
        }
    }

    private func savePosition() {
        guard !chapters.isEmpty else { return }
        library.setReaderPosition(
            ReaderPosition(chapter: chapterIndex, paragraph: paragraphID ?? 0),
            for: book
        )
    }
}
