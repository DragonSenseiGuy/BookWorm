import SwiftUI
import AVKit

// MARK: - Vertical Paging Reel Feed

struct VideoFeedView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var activeID: String?

    let reels = AppContent.reels

    init(initialReelID: String? = nil) {
        _activeID = State(initialValue: initialReelID)
    }

    var body: some View {
        GeometryReader { geo in
            // GeometryReader respects the safe area here, so `insets` are the real
            // device insets while the pages still fill the entire screen below.
            let insets = geo.safeAreaInsets
            let pageWidth = geo.size.width + insets.leading + insets.trailing
            let pageHeight = geo.size.height + insets.top + insets.bottom

            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(reels) { reel in
                        ReelPage(
                            reel: reel,
                            isActive: activeID == reel.id,
                            safeArea: insets,
                            onClose: { dismiss() }
                        )
                        .frame(width: pageWidth, height: pageHeight)
                        .id(reel.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $activeID)
            .scrollIndicators(.hidden)
            .ignoresSafeArea()
        }
        .background(.black)
        .statusBarHidden()
        .onAppear { if activeID == nil { activeID = reels.first?.id } }
    }
}

// MARK: - Single Reel Page

struct ReelPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let reel: Reel
    let isActive: Bool
    let safeArea: EdgeInsets
    let onClose: () -> Void

    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var isMuted = true
    @AppStorage private var liked: Bool
    @AppStorage private var bookmarked: Bool

    /// Solid dark chip used behind controls for reliable contrast over the cover.
    private let controlBackground = Color.black.opacity(0.55)

    init(reel: Reel, isActive: Bool, safeArea: EdgeInsets, onClose: @escaping () -> Void) {
        self.reel = reel
        self.isActive = isActive
        self.safeArea = safeArea
        self.onClose = onClose

        let player = Self.videoURL(for: reel.videoFilename).map(AVPlayer.init(url:))
        player?.isMuted = true
        _player = State(initialValue: player)
        _liked = AppStorage(wrappedValue: false, "reels.\(reel.id).liked")
        _bookmarked = AppStorage(wrappedValue: false, "reels.\(reel.id).bookmarked")
    }

    var body: some View {
        ZStack {
            videoLayer

            LinearGradient(
                colors: [.black.opacity(0.35), .clear, .clear, .black.opacity(0.55)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
            playPauseLayer
            actionRail
            bottomBar
            topBar
        }
        .onAppear {
            updatePlayback(isActive: isActive)
        }
        .onChange(of: isActive) { _, active in
            updatePlayback(isActive: active)
        }
        .onDisappear {
            player?.pause()
            isPlaying = false
        }
        .onReceive(NotificationCenter.default.publisher(
            for: AVPlayerItem.didPlayToEndTimeNotification,
            object: player?.currentItem
        )) { _ in
            guard isActive else { return }
            player?.seek(to: .zero)
            player?.play()
            isPlaying = true
        }
    }

    private var videoLayer: some View {
        Group {
            if let player {
                VideoPlayer(player: player)
                    .disabled(true)
                    .aspectRatio(9 / 16, contentMode: .fill)
                    .clipped()
                    .accessibilityHidden(true)
            } else {
                missingVideoPlaceholder
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture {
            togglePlayback()
        }
    }

    private var missingVideoPlaceholder: some View {
        ZStack {
            LifeExperimentCover()

            VStack(spacing: 12) {
                Image(systemName: "video.slash.fill")
                    .font(.system(size: 34, weight: .semibold))
                Text("Trailer unavailable")
                    .font(.headline)
                Text("This trailer is not included in this version of the app.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .foregroundStyle(.white)
            .padding(22)
            .background(controlBackground, in: .rect(cornerRadius: 18))
            .padding(.horizontal, 36)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Top bar

    private var topBar: some View {
        VStack {
            HStack(spacing: 14) {
                Button(action: onClose) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(controlBackground, in: .circle)
                }
                .accessibilityLabel("Close trailers")

                Text("Trailers")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)

                Spacer()

                if player != nil {
                    Button {
                        isMuted.toggle()
                        player?.isMuted = isMuted
                    } label: {
                        Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(controlBackground, in: .circle)
                    }
                    .accessibilityLabel(isMuted ? "Unmute video" : "Mute video")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, safeArea.top + 8)
            Spacer()
        }
    }

    // MARK: Play / pause

    private var playPauseLayer: some View {
        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
            .font(.system(size: 30, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 84, height: 84)
            .background(controlBackground, in: .circle)
            .opacity(isPlaying ? 0 : 1)
            .scaleEffect(reduceMotion || !isPlaying ? 1 : 0.6)
            .animation(
                reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.7),
                value: isPlaying
            )
    }

    // MARK: Right action rail

    private var actionRail: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(spacing: 22) {
                    RailButton(
                        symbol: liked ? "hand.thumbsup.fill" : "hand.thumbsup",
                        label: liked ? "Liked" : "Like",
                        background: controlBackground,
                        tint: liked ? Color(red: 0.95, green: 0.3, blue: 0.4) : nil,
                        accessibilityLabel: liked ? "Unlike \(reel.title)" : "Like \(reel.title)"
                    ) { withAnimation(reduceMotion ? nil : .bouncy) { liked.toggle() } }

                    ShareLink(item: shareText) {
                        RailButtonContent(
                            symbol: "square.and.arrow.up",
                            label: "Share",
                            background: controlBackground
                        )
                    }
                    .accessibilityLabel("Share \(reel.title)")

                    RailButton(
                        symbol: bookmarked ? "bookmark.fill" : "bookmark",
                        label: bookmarked ? "Saved" : "Save",
                        background: controlBackground,
                        tint: bookmarked ? Color(red: 0.95, green: 0.7, blue: 0.2) : nil,
                        accessibilityLabel: bookmarked ? "Remove \(reel.title) bookmark" : "Bookmark \(reel.title)"
                    ) { withAnimation(reduceMotion ? nil : .bouncy) { bookmarked.toggle() } }
                }
                .padding(.trailing, 14)
            }
            .padding(.bottom, 150)
        }
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Spacer()
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(reel.author)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                    }
                    Text(reel.title)
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                    Text(reel.tagline)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(2)
                }
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.trailing, 70)

            Button(action: onClose) {
                Image(systemName: "house.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 130, height: 46)
                    .background(controlBackground, in: .capsule)
            }
            .accessibilityLabel("Return home")
            .padding(.top, 14)

            // Instagram-style scrubber pinned to the bottom of the screen.
            progressBar
                .padding(.top, 14)
        }
        .padding(.bottom, safeArea.bottom + 10)
    }

    private var progressBar: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.25))
                    Capsule().fill(.white)
                        .frame(width: geo.size.width * playbackProgress)
                }
            }
        }
        .frame(height: 4)
        .padding(.horizontal, 16)
    }

    private var playbackProgress: CGFloat {
        guard
            let player,
            player.currentItem?.status == .readyToPlay
        else { return 0 }

        let duration = player.currentItem?.duration.seconds ?? 0
        let currentTime = player.currentTime().seconds
        guard duration.isFinite, duration > 0, currentTime.isFinite else { return 0 }
        return min(max(currentTime / duration, 0), 1)
    }

    private var shareText: String {
        "Watch \(reel.title) by \(reel.author) in BookWorm — \(reel.tagline)"
    }

    private func togglePlayback() {
        guard let player, isActive else { return }
        if isPlaying {
            player.pause()
        } else {
            player.play()
        }
        withAnimation(reduceMotion ? nil : .snappy) {
            isPlaying.toggle()
        }
    }

    private func updatePlayback(isActive: Bool) {
        guard let player else {
            isPlaying = false
            return
        }

        if isActive {
            player.play()
            isPlaying = true
        } else {
            player.pause()
            isPlaying = false
        }
    }

    private static func videoURL(for filename: String) -> URL? {
        let file = filename as NSString
        let name = file.deletingPathExtension
        let fileExtension = file.pathExtension
        return Bundle.main.url(forResource: name, withExtension: fileExtension, subdirectory: "Videos")
            ?? Bundle.main.url(forResource: name, withExtension: fileExtension)
    }
}

// MARK: - Solid Rail Button

struct RailButton: View {
    let symbol: String
    let label: String
    var background: Color
    var tint: Color? = nil
    let accessibilityLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            RailButtonContent(
                symbol: symbol,
                label: label,
                background: background,
                tint: tint
            )
        }
        .accessibilityLabel(accessibilityLabel)
    }
}

struct RailButtonContent: View {
    let symbol: String
    let label: String
    var background: Color
    var tint: Color? = nil

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(tint ?? .white)
                .frame(width: 56, height: 56)
                .background(background, in: .circle)

            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white)
        }
    }
}

#Preview {
    VideoFeedView()
}
