import SwiftUI

// MARK: - Conical Flask Shape

struct Flask: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        let neckW = w * 0.26
        let neckH = h * 0.28
        let cx = rect.midX

        // Neck
        p.move(to: CGPoint(x: cx - neckW / 2, y: rect.minY))
        p.addLine(to: CGPoint(x: cx - neckW / 2, y: rect.minY + neckH))
        // Slope out to base
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - h * 0.04))
        p.addQuadCurve(
            to: CGPoint(x: rect.minX + w * 0.12, y: rect.maxY),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        p.addLine(to: CGPoint(x: rect.maxX - w * 0.12, y: rect.maxY))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY - h * 0.04),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        p.addLine(to: CGPoint(x: cx + neckW / 2, y: rect.minY + neckH))
        p.addLine(to: CGPoint(x: cx + neckW / 2, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Stylized "The Life Experiment" Cover

/// Hand-drawn cover art evoking the book — used in place of real artwork.
struct LifeExperimentCover: View {
    var showTitle: Bool = true

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.97, green: 0.93, blue: 0.88), location: 0),
                        .init(color: Color(red: 0.96, green: 0.89, blue: 0.83), location: 0.55),
                        .init(color: Color(red: 0.86, green: 0.36, blue: 0.36), location: 0.55),
                        .init(color: Color(red: 0.80, green: 0.28, blue: 0.30), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )

                ForEach(0..<5, id: \.self) { i in
                    let angle = Double(i - 2) * 14
                    Capsule()
                        .fill(Color(red: 0.7, green: 0.75, blue: 0.45))
                        .frame(width: w * 0.008, height: w * 0.55)
                        .rotationEffect(.degrees(angle))
                        .offset(y: -w * 0.18)
                }

                ForEach(flowerPositions) { pos in
                    Image(systemName: "camera.macro")
                        .font(.system(size: w * pos.size))
                        .foregroundStyle(Color(red: 0.85, green: 0.2, blue: 0.18))
                        .position(x: w * pos.x, y: w * pos.y)
                }

                Flask()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.2, green: 0.65, blue: 0.68), Color(red: 0.1, green: 0.45, blue: 0.52)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .overlay(
                        Flask().stroke(.white.opacity(0.5), lineWidth: 1.5)
                    )
                    .frame(width: w * 0.42, height: w * 0.5)
                    .overlay(sparkles(w: w * 0.42))
                    .position(x: w * 0.5, y: w * 0.95)

                if showTitle {
                    titleOverlay(w: w)
                }
            }
        }
        .clipped()
    }

    private func titleOverlay(w: CGFloat) -> some View {
        let tagline = Text("Two lost strangers. One life-changing decision.")
            .font(.system(size: w * 0.032, weight: .semibold, design: .serif))
            .italic()
            .foregroundStyle(Color(red: 0.5, green: 0.18, blue: 0.18))

        let title = Text("THE\nLIFE\nEXPERIMENT")
            .font(.system(size: w * 0.13, weight: .heavy, design: .serif))
            .foregroundStyle(Color(red: 0.45, green: 0.28, blue: 0.12))

        let author = Text("JESS KITCHING")
            .font(.system(size: w * 0.085, weight: .heavy, design: .serif))
            .foregroundStyle(.white)

        return VStack {
            tagline.padding(.top, w * 0.06)
            title
                .multilineTextAlignment(.center)
                .lineSpacing(-w * 0.02)
                .padding(.top, w * 0.01)
            Spacer()
            author.padding(.bottom, w * 0.05)
        }
        .frame(maxWidth: .infinity)
    }

    private func sparkles(w: CGFloat) -> some View {
        ForEach(sparklePositions) { pos in
            Circle()
                .fill(.white.opacity(0.9))
                .frame(width: w * 0.025, height: w * 0.025)
                .position(x: w * pos.x, y: w * pos.y)
        }
    }

    private var flowerPositions: [Decor] {
        [
            Decor(x: 0.22, y: 0.30, size: 0.12), Decor(x: 0.78, y: 0.26, size: 0.13),
            Decor(x: 0.30, y: 0.52, size: 0.10), Decor(x: 0.72, y: 0.50, size: 0.11),
            Decor(x: 0.50, y: 0.20, size: 0.10), Decor(x: 0.85, y: 0.62, size: 0.08),
        ]
    }

    private var sparklePositions: [Decor] {
        [Decor(x: 0.4, y: 0.55), Decor(x: 0.6, y: 0.6), Decor(x: 0.5, y: 0.72),
         Decor(x: 0.35, y: 0.7), Decor(x: 0.65, y: 0.78)]
    }
}

private struct Decor: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat = 0
}

#Preview {
    LifeExperimentCover()
        .frame(width: 300, height: 450)
}
