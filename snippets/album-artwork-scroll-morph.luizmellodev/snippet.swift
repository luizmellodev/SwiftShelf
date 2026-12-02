import SwiftUI

// MARK: - Model

public struct AlbumArtworkScrollMorphTrack: Identifiable, Hashable {
    public let id: String
    public let title: String
    public let duration: TimeInterval
    public let isExplicit: Bool

    public init(title: String, duration: TimeInterval, isExplicit: Bool = false) {
        self.id = title
        self.title = title
        self.duration = duration
        self.isExplicit = isExplicit
    }
}

/// An album or playlist. Artwork is a mesh gradient plus an SF Symbol, so the
/// snippet needs no image assets: swap `AlbumArtworkScrollMorphArtwork` for your image view.
public struct AlbumArtworkScrollMorphAlbum: Identifiable, Hashable {
    public let id: String
    public let title: String
    public let artist: String
    public let genre: String
    public let year: Int
    public let systemImage: String
    /// 3 colors: they paint the artwork and the soft wash behind the header.
    public let colors: [Color]
    public let tracks: [AlbumArtworkScrollMorphTrack]

    public init(title: String, artist: String, genre: String, year: Int, systemImage: String, colors: [Color], tracks: [AlbumArtworkScrollMorphTrack]) {
        precondition(colors.count == 3, "AlbumArtworkScrollMorphAlbum needs 3 colors.")
        self.id = title + artist
        self.title = title
        self.artist = artist
        self.genre = genre
        self.year = year
        self.systemImage = systemImage
        self.colors = colors
        self.tracks = tracks
    }

    var totalMinutes: Int { Int(tracks.reduce(0) { $0 + $1.duration } / 60) }
}

// MARK: - Screen

/// An album screen whose big centered artwork travels with the scroll.
///
/// The artwork is drawn once, above everything, at a rect interpolated between
/// its slot in the scrolling header and a thumbnail slot in the custom top bar.
/// The interpolation is driven only by the scroll offset, so it moves in exact
/// proportion to your finger: it shrinks and drifts up until it docks next to the
/// title in the bar (which fades in around it), and scrolling back reverses it.
/// Pulling down past the top stretches it a little.
public struct AlbumArtworkScrollMorph: View {
    let album: AlbumArtworkScrollMorphAlbum
    var tint: Color
    var artworkSize: CGFloat
    var scrollPosition: Binding<ScrollPosition>?
    var onBack: (() -> Void)?
    var onPlay: (_ shuffled: Bool) -> Void
    var onSelectTrack: (AlbumArtworkScrollMorphTrack) -> Void

    @State private var localPosition = ScrollPosition(edge: .top)
    @State private var offset: CGFloat = 0
    /// Live frame of the artwork's slot in the header (it moves with the scroll).
    @State private var slotFrame: CGRect = .zero
    /// Frame of the thumbnail slot in the top bar.
    @State private var thumbFrame: CGRect = .zero
    @State private var playingID: String?

    private let barHeight: CGFloat = 52
    private let space = "AlbumArtworkScrollMorphSpace"

    public init(
        album: AlbumArtworkScrollMorphAlbum,
        tint: Color = Color(red: 0.98, green: 0.26, blue: 0.38),
        artworkSize: CGFloat = 250,
        scrollPosition: Binding<ScrollPosition>? = nil,
        onBack: (() -> Void)? = nil,
        onPlay: @escaping (_ shuffled: Bool) -> Void = { _ in },
        onSelectTrack: @escaping (AlbumArtworkScrollMorphTrack) -> Void = { _ in }
    ) {
        self.album = album
        self.tint = tint
        self.artworkSize = artworkSize
        self.scrollPosition = scrollPosition
        self.onBack = onBack
        self.onPlay = onPlay
        self.onSelectTrack = onSelectTrack
    }

    /// 0 at rest, 1 once the artwork is docked in the bar.
    private var progress: CGFloat { min(max(offset / (artworkSize * 0.95), 0), 1) }
    private var barFade: CGFloat { min(max((progress - 0.72) / 0.28, 0), 1) }
    private var isDocked: Bool { progress >= 1 }

    public var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                header
                trackList
            }
            .scrollPosition(scrollPosition ?? $localPosition)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, value in
                offset = value
            }

            topBar
        }
        .overlay(alignment: .topLeading) { flyingArtwork }
        .coordinateSpace(.named(space))
        .background(Color(.systemBackground))
        .sensoryFeedback(.impact(weight: .light), trigger: isDocked)
        .sensoryFeedback(.selection, trigger: playingID)
    }

    // MARK: Artwork

    private var flyingArtwork: some View {
        // Overscroll stretches the art around its top center.
        let stretch = 1 + max(-offset, 0) / 320
        let big = CGRect(
            x: slotFrame.midX - slotFrame.width * stretch / 2,
            y: slotFrame.minY,
            width: slotFrame.width * stretch,
            height: slotFrame.height * stretch
        )
        let t = progress
        let rect = CGRect(
            x: big.minX + (thumbFrame.minX - big.minX) * t,
            y: big.minY + (thumbFrame.minY - big.minY) * t,
            width: big.width + (thumbFrame.width - big.width) * t,
            height: big.height + (thumbFrame.height - big.height) * t
        )

        return AlbumArtworkScrollMorphArtwork(album: album, cornerRadius: 12 - 6 * t)
            .shadow(color: .black.opacity(0.28 * (1 - t)), radius: 24 * (1 - t), y: 14 * (1 - t))
            .frame(width: max(rect.width, 1), height: max(rect.height, 1))
            .offset(x: rect.minX, y: rect.minY)
            .opacity(slotFrame == .zero || thumbFrame == .zero ? 0 : 1)
            .allowsHitTesting(false)
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 0) {
            // Slot for the artwork, which is drawn in the overlay above.
            Color.clear
                .frame(width: artworkSize, height: artworkSize)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { slotFrame = $0 }
                .padding(.top, barHeight + 8)
                .accessibilityHidden(true)

            Text(album.title)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
                .padding(.top, 22)
            Text(album.artist)
                .font(.title3)
                .foregroundStyle(tint)
                .padding(.top, 2)
            Text("\(album.genre.uppercased()) · \(String(album.year))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.top, 4)

            HStack(spacing: 14) {
                actionButton("Play", systemImage: "play.fill") { play(shuffled: false) }
                actionButton("Shuffle", systemImage: "shuffle") { play(shuffled: true) }
            }
            .padding(.top, 18)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
            // A wash of the artwork colors that scrolls with the header.
            LinearGradient(
                colors: [album.colors[0].opacity(0.32), album.colors[1].opacity(0.12), .clear],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: 760)
            .offset(y: -360)
        }
    }

    private func actionButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(AlbumArtworkScrollMorphPressStyle())
    }

    // MARK: Tracks

    private var trackList: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(album.tracks.enumerated()), id: \.element.id) { index, track in
                Button {
                    playingID = track.id
                    onSelectTrack(track)
                } label: {
                    trackRow(index: index, track: track)
                }
                .buttonStyle(AlbumArtworkScrollMorphRowStyle())
                .accessibilityLabel("\(track.title), \(time(track.duration))\(track.isExplicit ? ", explicit" : "")")
                .accessibilityAddTraits(playingID == track.id ? .isSelected : [])
            }

            Text("\(album.tracks.count) songs, \(album.totalMinutes) minutes")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 40)
        }
    }

    private func trackRow(index: Int, track: AlbumArtworkScrollMorphTrack) -> some View {
        let isPlaying = playingID == track.id
        return HStack(spacing: 14) {
            Group {
                if isPlaying {
                    Image(systemName: "waveform")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(tint)
                        .symbolEffect(.variableColor.iterative, options: .repeating, isActive: true)
                } else {
                    Text("\(index + 1)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 22)

            Text(track.title)
                .font(.body)
                .foregroundStyle(isPlaying ? tint : .primary)
                .lineLimit(1)

            if track.isExplicit {
                Image(systemName: "e.square.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Text(time(track.duration))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .frame(height: 50)
        .overlay(alignment: .bottom) {
            Divider().padding(.leading, 56)
        }
        .contentShape(Rectangle())
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 0) {
            Group {
                if let onBack {
                    barButton("chevron.left", label: "Back", action: onBack)
                } else {
                    Color.clear.frame(width: 36, height: 36)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                // Docking slot for the artwork.
                Color.clear
                    .frame(width: 30, height: 30)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { thumbFrame = $0 }
                Text(album.title)
                    .font(.headline)
                    .lineLimit(1)
                    .opacity(barFade)
                    .offset(y: 6 * (1 - barFade))
            }
            .accessibilityHidden(barFade < 0.5)

            Spacer(minLength: 8)

            barButton("ellipsis", label: "More", action: {})
        }
        .padding(.horizontal, 14)
        .frame(height: barHeight)
        .background {
            Rectangle()
                .fill(.bar)
                .overlay(alignment: .bottom) { Divider() }
                .opacity(barFade)
                .ignoresSafeArea(edges: .top)
        }
    }

    private func barButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(barFade > 0.5 ? tint : Color.primary)
                .frame(width: 36, height: 36)
                // The glass circle melts away as the solid bar arrives.
                .background(Circle().fill(.ultraThinMaterial).opacity(1 - barFade))
                .contentShape(Circle())
        }
        .buttonStyle(AlbumArtworkScrollMorphPressStyle())
        .accessibilityLabel(label)
    }

    // MARK: Actions

    private func play(shuffled: Bool) {
        let track = shuffled ? album.tracks.randomElement() : album.tracks.first
        playingID = track?.id
        onPlay(shuffled)
    }

    private func time(_ seconds: TimeInterval) -> String {
        let s = max(Int(seconds), 0)
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

// MARK: - Artwork

/// Square cover art: a mesh gradient with a symbol.
public struct AlbumArtworkScrollMorphArtwork: View {
    let album: AlbumArtworkScrollMorphAlbum
    var cornerRadius: CGFloat

    public init(album: AlbumArtworkScrollMorphAlbum, cornerRadius: CGFloat = 12) {
        self.album = album
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let a = album.colors[0], b = album.colors[1], c = album.colors[2]
            ZStack {
                MeshGradient(
                    width: 3, height: 3,
                    points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.4, 0.6], [1, 0.5], [0, 1], [0.5, 1], [1, 1]],
                    colors: [a, b, c, b, c, a, c, a, b]
                )
                LinearGradient(colors: [.white.opacity(0.2), .clear], startPoint: .topLeading, endPoint: .center)
                Image(systemName: album.systemImage)
                    .resizable()
                    .scaledToFit()
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.white.opacity(0.92))
                    .frame(width: side * 0.42, height: side * 0.42)
                    .shadow(color: .black.opacity(0.2), radius: side * 0.04, y: side * 0.02)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Helpers

private struct AlbumArtworkScrollMorphPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

private struct AlbumArtworkScrollMorphRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Color(.systemFill).opacity(configuration.isPressed ? 1 : 0))
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Sample Data

public extension AlbumArtworkScrollMorphAlbum {
    static let samples: [AlbumArtworkScrollMorphAlbum] = [
        AlbumArtworkScrollMorphAlbum(
            title: "Tidal Hours",
            artist: "Juniper Hale",
            genre: "Electronic",
            year: 2026,
            systemImage: "water.waves",
            colors: [Color(red: 0.12, green: 0.52, blue: 0.78), Color(red: 0.14, green: 0.24, blue: 0.56), Color(red: 0.32, green: 0.82, blue: 0.76)],
            tracks: [
                AlbumArtworkScrollMorphTrack(title: "First Light on the Pier", duration: 204),
                AlbumArtworkScrollMorphTrack(title: "Salt & Static", duration: 187),
                AlbumArtworkScrollMorphTrack(title: "Undertow", duration: 232, isExplicit: true),
                AlbumArtworkScrollMorphTrack(title: "Glass Harbor", duration: 199),
                AlbumArtworkScrollMorphTrack(title: "Low Tide Radio", duration: 221),
                AlbumArtworkScrollMorphTrack(title: "Paper Boats", duration: 176),
                AlbumArtworkScrollMorphTrack(title: "Brine", duration: 245, isExplicit: true),
                AlbumArtworkScrollMorphTrack(title: "Lighthouse Keeper", duration: 263),
                AlbumArtworkScrollMorphTrack(title: "Drift Signal", duration: 190),
                AlbumArtworkScrollMorphTrack(title: "Seaglass", duration: 208),
                AlbumArtworkScrollMorphTrack(title: "Night Ferry", duration: 251),
                AlbumArtworkScrollMorphTrack(title: "Tidal Hours", duration: 297),
            ]
        ),
        AlbumArtworkScrollMorphAlbum(
            title: "Afterglow District",
            artist: "Mira Sol",
            genre: "Alternative",
            year: 2025,
            systemImage: "moon.stars.fill",
            colors: [Color(red: 0.22, green: 0.17, blue: 0.47), Color(red: 0.56, green: 0.31, blue: 0.86), Color(red: 0.96, green: 0.56, blue: 0.5)],
            tracks: [
                AlbumArtworkScrollMorphTrack(title: "Streetlights", duration: 215),
                AlbumArtworkScrollMorphTrack(title: "Afterglow District", duration: 241),
                AlbumArtworkScrollMorphTrack(title: "Last Train Home", duration: 228),
                AlbumArtworkScrollMorphTrack(title: "Rooftop Static", duration: 196),
            ]
        ),
    ]

    static var sample: AlbumArtworkScrollMorphAlbum { samples[0] }
}

// MARK: - Preview

#Preview("Album Artwork Scroll Morph") {
    NavigationStack {
        AlbumArtworkScrollMorph(album: .sample, onBack: {})
            .toolbarVisibility(.hidden, for: .navigationBar)
    }
}
