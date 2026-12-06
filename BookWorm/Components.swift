import SwiftUI

// MARK: - Theme

/// BookWorm is dark-only: neutral near-black surfaces, hairline borders, one warm accent.
enum Theme {
    static let background = Color(red: 0.039, green: 0.039, blue: 0.043)
    static let surface = Color(red: 0.075, green: 0.075, blue: 0.082)
    static let elevated = Color(red: 0.11, green: 0.11, blue: 0.118)
    static let border = Color.white.opacity(0.08)
    static let textPrimary = Color(red: 0.93, green: 0.93, blue: 0.94)
    static let textSecondary = Color(red: 0.68, green: 0.68, blue: 0.71)
    static let textTertiary = Color(red: 0.56, green: 0.56, blue: 0.59)
    static let accent = Color(red: 0.89, green: 0.70, blue: 0.42)

    static let horizontalPadding: CGFloat = 16
    static let cornerRadius: CGFloat = 12
    static let coverRadius: CGFloat = 4
    static let readableWidth: CGFloat = 720

    static func coverGridColumns(for size: DynamicTypeSize) -> [GridItem] {
        let minimum: CGFloat = size.isAccessibilitySize ? 150 : 100
        return [GridItem(.adaptive(minimum: minimum, maximum: minimum * 1.6), spacing: 16, alignment: .top)]
    }
}

extension View {
    /// Surface fill with a hairline border, the only card treatment in the app.
    func card(cornerRadius: CGFloat = Theme.cornerRadius) -> some View {
        background(Theme.surface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 1)
            }
    }

    /// Caps content width. Use `.leading` under large navigation titles so content lines up with the title.
    func readableWidth(
        _ width: CGFloat = Theme.readableWidth,
        alignment: HorizontalAlignment = .center
    ) -> some View {
        frame(maxWidth: width, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    }

    func screenBackground() -> some View {
        background(Theme.background.ignoresSafeArea())
            // Covers and text must not show through behind the navigation title.
            .scrollEdgeEffectStyle(.hard, for: .top)
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(Theme.background)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 16)
            .background(Theme.textPrimary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 16)
            .background(
                configuration.isPressed ? Theme.elevated : Theme.surface,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 1)
            }
            .opacity(isEnabled ? 1 : 0.4)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

// MARK: - Pill

struct Pill: View {
    let title: String
    var isSelected = false

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(isSelected ? Theme.background : Theme.textSecondary)
            .padding(.horizontal, 14)
            .frame(minHeight: 34)
            .background(isSelected ? Theme.textPrimary : Theme.surface, in: Capsule())
            .overlay {
                Capsule().strokeBorder(isSelected ? .clear : Theme.border, lineWidth: 1)
            }
    }
}

// MARK: - Section Header

struct SectionHeader<Accessory: View>: View {
    let title: String
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            accessory()
        }
    }
}

extension SectionHeader where Accessory == EmptyView {
    init(_ title: String) {
        self.init(title: title) { EmptyView() }
    }
}

// MARK: - Progress Bar

struct ReadingProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.elevated)
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: proxy.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}

// MARK: - Book Cover

struct BookCover: View {
    let title: String
    var imageURL: URL?
    var cornerRadius: CGFloat = Theme.coverRadius

    init(book: Book, cornerRadius: CGFloat = Theme.coverRadius) {
        title = book.title
        imageURL = book.thumbnailURL
        self.cornerRadius = cornerRadius
    }

    var body: some View {
        Rectangle()
            .fill(Theme.elevated)
            .overlay {
                if let imageURL {
                    AsyncImage(
                        url: imageURL,
                        transaction: Transaction(animation: .easeOut(duration: 0.2))
                    ) { phase in
                        if case .success(let image) = phase {
                            image
                                .resizable()
                                .scaledToFill()
                        } else {
                            placeholder
                        }
                    }
                } else {
                    placeholder
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 1)
            }
    }

    private var placeholder: some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.textTertiary)
            .lineLimit(4)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(8)
    }
}

// MARK: - Book Tile

/// Cover with title and author beneath it, used by shelves and grids.
struct BookTile<Footer: View>: View {
    let book: Book
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            BookCover(book: book)
                .aspectRatio(2 / 3, contentMode: .fit)

            VStack(alignment: .leading, spacing: 2) {
                Text(book.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                Text(book.authorText)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                footer()
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
    }
}

extension BookTile where Footer == EmptyView {
    init(book: Book) {
        self.init(book: book) { EmptyView() }
    }
}

// MARK: - Book Row

/// Compact list row: small cover, title, author, optional trailing content.
struct BookRow<Trailing: View>: View {
    let book: Book
    var detail: String?
    @ViewBuilder var trailing: () -> Trailing
    @ScaledMetric(relativeTo: .body) private var coverWidth = 48

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            BookCover(book: book)
                .frame(width: coverWidth, height: coverWidth * 1.5)

            VStack(alignment: .leading, spacing: 3) {
                Text(book.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                Text(book.authorText)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trailing()
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

extension BookRow where Trailing == EmptyView {
    init(book: Book, detail: String? = nil) {
        self.init(book: book, detail: detail) { EmptyView() }
    }
}

// MARK: - Key/Value Rows

struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                labelText
                Spacer(minLength: 12)
                valueText
                    .multilineTextAlignment(.trailing)
            }
            VStack(alignment: .leading, spacing: 2) {
                labelText
                valueText
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.subheadline)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private var labelText: some View {
        Text(label)
            .foregroundStyle(Theme.textSecondary)
            .fixedSize()
    }

    private var valueText: some View {
        Text(value)
            .foregroundStyle(Theme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct RowDivider: View {
    var leading: CGFloat = 0

    var body: some View {
        Rectangle()
            .fill(Theme.border)
            .frame(height: 1)
            .padding(.leading, leading)
    }
}

// MARK: - Status Message

/// Inline empty/error state shared by catalog and marketplace screens.
struct StatusMessage: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?
    /// Whole-screen empty state: centred, without the card.
    var fillsScreen = false

    var body: some View {
        if fillsScreen {
            content.frame(maxHeight: .infinity)
        } else {
            content.card()
        }
    }

    private var content: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Theme.textTertiary)
                .padding(.bottom, 4)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
            Text(message)
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.secondary)
                    .fixedSize()
                    .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
    }
}

// MARK: - Text Field

struct FieldBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.body)
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, 14)
            .frame(minHeight: 46)
            .card(cornerRadius: 10)
    }
}

extension View {
    func fieldStyle() -> some View {
        modifier(FieldBackground())
    }
}
