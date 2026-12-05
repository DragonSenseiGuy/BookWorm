import SwiftUI

// MARK: - Theme

enum Theme {
    static let background = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? .systemGroupedBackground
            : UIColor(red: 0.97, green: 0.95, blue: 0.91, alpha: 1)
    })
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    static let accent = Color(red: 0.48, green: 0.25, blue: 0.64)
    static let ring = accent
    static let searchField = Color(uiColor: .secondarySystemBackground)
    static let warmPaper = Color(red: 0.97, green: 0.95, blue: 0.91)
    static let warmHighlight = Color(red: 0.94, green: 0.88, blue: 0.82)
}

// MARK: - Placeholder Book Cover

/// A stylized cover stand-in used in place of real artwork.
struct BookCover: View {
    let title: String
    let colors: [Color]
    let symbol: String
    var imageURL: URL? = nil
    var cornerRadius: CGFloat = 6
    var showsTitle = true

    var body: some View {
        Group {
            if let imageURL {
                AsyncImage(
                    url: imageURL,
                    transaction: Transaction(animation: .easeInOut(duration: 0.2))
                ) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                            .background(.black.opacity(0.08))
                    case .empty:
                        placeholder
                            .overlay {
                                ProgressView()
                                    .tint(.white)
                            }
                    case .failure:
                        placeholder
                    @unknown default:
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
                .stroke(.white.opacity(0.15), lineWidth: 0.5)
        }
    }

    private var placeholder: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .overlay(alignment: .center) {
                Image(systemName: symbol)
                    .font(.system(size: showsTitle ? 40 : 28))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .overlay(alignment: .bottom) {
                if showsTitle {
                    Text(title.uppercased())
                        .font(.system(size: 11, weight: .heavy, design: .serif))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 6)
                        .padding(.bottom, 10)
                }
            }
    }
}
