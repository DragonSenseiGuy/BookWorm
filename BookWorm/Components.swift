import SwiftUI

// MARK: - Theme

enum Theme {
    static let background = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.08, green: 0.07, blue: 0.09, alpha: 1)
            : UIColor(red: 0.98, green: 0.95, blue: 0.97, alpha: 1)
    })
    static let surface = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.14, green: 0.13, blue: 0.16, alpha: 1)
            : .white
    })
    static let accent = Color(red: 0.90, green: 0.05, blue: 0.34)
    static let ring = accent
    static let searchField = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.15, green: 0.14, blue: 0.17, alpha: 1)
            : .white
    })
    static let warmPaper = Color(red: 0.98, green: 0.95, blue: 0.97)
    static let warmHighlight = Color(red: 0.99, green: 0.88, blue: 0.93)
    static let inkSurface = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.19, green: 0.17, blue: 0.22, alpha: 1)
            : UIColor(red: 0.09, green: 0.08, blue: 0.10, alpha: 1)
    })
    static let hairline = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.10)
            : UIColor.black.withAlphaComponent(0.07)
    })
}

struct InkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(Theme.inkSurface, in: Capsule())
            .overlay {
                Capsule().stroke(Theme.hairline, lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct EditorialOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Theme.surface, in: Capsule())
            .overlay {
                Capsule().stroke(Theme.hairline, lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

extension ButtonStyle where Self == InkButtonStyle {
    static var ink: InkButtonStyle { InkButtonStyle() }
}

extension ButtonStyle where Self == EditorialOutlineButtonStyle {
    static var editorialOutline: EditorialOutlineButtonStyle { EditorialOutlineButtonStyle() }
}

// MARK: - Placeholder Book Cover

/// A typographic cover stand-in used in place of real artwork.
struct BookCover: View {
    let title: String
    let colors: [Color]
    let symbol: String
    var imageURL: URL? = nil
    var cornerRadius: CGFloat = 8
    var showsTitle = true

    var body: some View {
        Color.clear
            .overlay { coverContent }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(.black.opacity(0.12), lineWidth: 0.5)
            }
    }

    private var coverContent: some View {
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
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)

            HStack {
                Rectangle()
                    .fill(.white.opacity(0.28))
                    .frame(width: 1)
                    .padding(.vertical, 8)
                Spacer()
            }
            .padding(.leading, 7)

            VStack(spacing: 0) {
                Text(initial)
                    .font(.system(size: showsTitle ? 42 : 30, weight: .bold, design: .serif))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.top, showsTitle ? 14 : 0)

                if showsTitle {
                    Spacer()
                    Text(title.uppercased())
                        .font(.system(size: 9, weight: .bold, design: .serif))
                        .tracking(0.7)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 9)
                }
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 0.8)
                .padding(1)
        }
    }

    private var initial: String {
        String((title.trimmingCharacters(in: .whitespacesAndNewlines).first ?? "B").uppercased())
    }
}
