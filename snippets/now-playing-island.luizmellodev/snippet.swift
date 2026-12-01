import SwiftUI

// MARK: - Model

/// The track shown in a `NowPlayingIsland`. Artwork is a gradient plus an SF
/// Symbol, so the snippet needs no assets.
public struct NowPlayingIslandTrack: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let artist: String
    public let duration: TimeInterval
    public let systemImage: String
    /// Two colors for the artwork gradient; the first also tints the waveform.
    public let colors: [Color]

    public init(title: String, artist: String, duration: TimeInterval, systemImage: String, colors: [Color]) {
        self.id = title + artist
        self.title = title
        self.artist = artist
        self.duration = duration
        self.systemImage = systemImage
        self.colors = colors.isEmpty ? [.pink, .orange] : colors
    }

    public static let samples: [NowPlayingIslandTrack] = [
        .init(title: "Slow Tide", artist: "Mareva", duration: 214, systemImage: "water.waves",
              colors: [Color(red: 1.0, green: 0.45, blue: 0.42), Color(red: 0.62, green: 0.22, blue: 0.62)]),
        .init(title: "Paper Planes at Noon", artist: "Hollow Coast", duration: 187, systemImage: "airplane",
              colors: [Color(red: 0.36, green: 0.78, blue: 0.98), Color(red: 0.24, green: 0.30, blue: 0.86)]),
    ]
}

// MARK: - Now Playing Island

/// Wraps a full-screen view with a Live Activity that lives in the Dynamic
/// Island. The black shape is anchored to the hardware cutout (derived from
/// the top safe area), so at rest it *is* the island. When playback is
/// active it widens a little to show tiny artwork on the left and a live
/// waveform on the right. Tap it and it springs open from that exact spot
/// into a large rounded panel with artwork, title, a scrubber and controls;
/// tap anywhere outside to spring it back into the island.
///
/// Use it at the root of a screen that reaches the top of the display, and
/// hide the navigation bar so nothing covers the island.
public struct NowPlayingIsland<Content: View>: View {
    let track: NowPlayingIslandTrack
    var externalExpanded: Binding<Bool>?
    var isActive: Bool
    let content: Content

    @State private var localExpanded = false
    @State private var isPlaying = true
    @State private var elapsed: TimeInterval
    @State private var clock: Task<Void, Never>?
    @State private var controlTaps = 0

    /// Extra width on each side of the cutout for the compact activity.
    private let compactSideWidth: CGFloat = 38
    private let expandedHeight: CGFloat = 206
    private let expandedMargin: CGFloat = 11

    /// - Parameters:
    ///   - isExpanded: Bind it to open or close the island from outside
    ///     (wrap your change in `withAnimation` to get the spring).
    ///   - isActive: Whether the compact activity (artwork + waveform) shows.
    ///     When `false` the shape is just the bare island. Change it inside
    ///     `withAnimation` to widen or shrink with a spring.
    public init(
        track: NowPlayingIslandTrack = NowPlayingIslandTrack.samples[0],
        isExpanded: Binding<Bool>? = nil,
        isActive: Bool = true,
        startAt elapsed: TimeInterval = 62,
        @ViewBuilder content: () -> Content
    ) {
        self.track = track
        self.externalExpanded = isExpanded
        self.isActive = isActive
        self.content = content()
        _elapsed = State(initialValue: elapsed)
    }

    private var expanded: Bool { isActive && (externalExpanded?.wrappedValue ?? localExpanded) }

    private func setExpanded(_ value: Bool) {
        let animation: Animation = value
            ? .spring(response: 0.5, dampingFraction: 0.74)
            : .spring(response: 0.42, dampingFraction: 0.86)
        withAnimation(animation) {
            if let externalExpanded { externalExpanded.wrappedValue = value } else { localExpanded = value }
        }
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                if expanded {
                    Rectangle()
                        .fill(.black.opacity(0.14))
                        .ignoresSafeArea()
                        .onTapGesture { setExpanded(false) }
                        .transition(.opacity)
                        .accessibilityLabel("Collapse player")
                        .accessibilityAddTraits(.isButton)
                }
            }
            .overlay {
                // Reads the top safe area from a reader that extends past it,
                // then pins the island to the hardware cutout.
                GeometryReader { proxy in
                    let cutout = NowPlayingIslandCutout(topInset: proxy.safeAreaInsets.top)
                    island(cutout: cutout, containerWidth: proxy.size.width)
                        .padding(.top, cutout.top)
                        .frame(width: proxy.size.width, alignment: .top)
                }
                .ignoresSafeArea(edges: .top)
            }
            .sensoryFeedback(trigger: expanded) { _, new in
                new ? .impact(weight: .medium) : .impact(weight: .light)
            }
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: isActive) { _, new in new }
            .sensoryFeedback(.selection, trigger: controlTaps)
            .onAppear(perform: startClock)
            .onDisappear { clock?.cancel() }
    }

    // MARK: Island

    private func island(cutout: NowPlayingIslandCutout, containerWidth: CGFloat) -> some View {
        let expandedWidth = max(containerWidth - expandedMargin * 2, cutout.size.width)
        let width = expanded ? expandedWidth : cutout.size.width + (isActive ? compactSideWidth * 2 : 0)
        let height = expanded ? expandedHeight : cutout.size.height
        let shape = RoundedRectangle(cornerRadius: expanded ? 44 : cutout.size.height / 2, style: .continuous)

        return ZStack {
            shape.fill(.black)

            compactContent
                .frame(width: cutout.size.width + compactSideWidth * 2)
                .opacity(isActive && !expanded ? 1 : 0)
                .scaleEffect(expanded ? 1.4 : (isActive ? 1 : 0.6))
                .blur(radius: isActive && !expanded ? 0 : 6)

            expandedContent
                .frame(width: expandedWidth, height: expandedHeight)
                .opacity(expanded ? 1 : 0)
                .scaleEffect(expanded ? 1 : 0.5, anchor: .top)
                .blur(radius: expanded ? 0 : 10)
                .allowsHitTesting(expanded)
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .shadow(color: .black.opacity(expanded ? 0.3 : 0), radius: 24, y: 12)
        .contentShape(shape)
        .onTapGesture { if isActive && !expanded { setExpanded(true) } }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: expanded ? .contain : .ignore)
        .accessibilityHidden(!isActive)
        .accessibilityLabel(expanded ? "Now playing" : "Now playing, \(track.title) by \(track.artist)")
        .accessibilityHint(expanded ? "" : "Expands the player")
        .accessibilityAddTraits(expanded ? [] : .isButton)
        .accessibilityAction(.escape) { setExpanded(false) }
    }

    /// Artwork and waveform sit in the side regions, clear of the cutout.
    private var compactContent: some View {
        HStack {
            NowPlayingIslandArtwork(track: track, size: 23, radius: 6)
            Spacer()
            NowPlayingIslandWaveform(isPlaying: isPlaying, color: track.colors[0], bars: 5, height: 15)
        }
        .padding(.horizontal, 8)
    }

    private var expandedContent: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                NowPlayingIslandArtwork(track: track, size: 58, radius: 14)
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title).font(.headline).foregroundStyle(.white).lineLimit(1)
                    Text(track.artist).font(.subheadline).foregroundStyle(.white.opacity(0.55)).lineLimit(1)
                }
                Spacer(minLength: 8)
                NowPlayingIslandWaveform(isPlaying: isPlaying, color: track.colors[0], bars: 6, height: 24)
            }

            scrubber

            HStack {
                Spacer()
                controlButton("backward.fill", size: 24, label: "Back 15 seconds") { seek(by: -15) }
                Spacer()
                controlButton(isPlaying ? "pause.fill" : "play.fill", size: 34, label: isPlaying ? "Pause" : "Play") {
                    isPlaying.toggle()
                }
                Spacer()
                controlButton("forward.fill", size: 24, label: "Forward 15 seconds") { seek(by: 15) }
                Spacer()
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 26)
        .padding(.bottom, 18)
    }

    private var scrubber: some View {
        let fraction = min(max(elapsed / track.duration, 0), 1)
        return HStack(spacing: 10) {
            Text(Self.format(elapsed))
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.22))
                    Capsule().fill(.white).frame(width: proxy.size.width * fraction)
                }
                .frame(height: 5)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0).onChanged { value in
                        elapsed = min(max(value.location.x / proxy.size.width, 0), 1) * track.duration
                    }
                )
            }
            .frame(height: 16)
            .accessibilityElement()
            .accessibilityLabel("Playback position")
            .accessibilityValue(Self.format(elapsed))
            .accessibilityAdjustableAction { direction in seek(by: direction == .increment ? 15 : -15) }
            Text("-" + Self.format(track.duration - elapsed))
        }
        .font(.caption2.monospacedDigit().weight(.medium))
        .foregroundStyle(.white.opacity(0.55))
    }

    private func controlButton(_ symbol: String, size: CGFloat, label: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            controlTaps += 1
        } label: {
            Image(systemName: symbol)
                .font(.system(size: size))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(.white)
                .frame(width: 44, height: 40)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Clock

    private func startClock() {
        clock?.cancel()
        clock = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard isPlaying else { continue }
                withAnimation(.linear(duration: 0.25)) {
                    elapsed = elapsed + 0.25 >= track.duration ? 0 : elapsed + 0.25
                }
            }
        }
    }

    private func seek(by seconds: TimeInterval) {
        elapsed = min(max(elapsed + seconds, 0), track.duration)
    }

    static func format(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded(.down)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

// MARK: - Cutout

/// Where the hardware Dynamic Island sits, derived from the top safe area.
/// Island devices report a top inset of 59-62pt; the cutout is ~126x37pt,
/// centered, vertically centered in the status bar band (top ≈ 11pt).
/// Devices without an island get a pill just below the status bar.
struct NowPlayingIslandCutout {
    let size: CGSize
    let top: CGFloat

    init(topInset: CGFloat) {
        size = CGSize(width: 126, height: 37)
        if topInset >= 51 {
            top = max(8, ((topInset - size.height) / 2).rounded())
        } else {
            top = max(topInset, 20) + 6
        }
    }
}

// MARK: - Pieces

private struct NowPlayingIslandArtwork: View {
    let track: NowPlayingIslandTrack
    let size: CGFloat
    let radius: CGFloat

    var body: some View {
        LinearGradient(colors: track.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Image(systemName: track.systemImage)
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundStyle(.white.opacity(0.92))
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Bars that dance on layered sine waves while playing and settle when paused.
private struct NowPlayingIslandWaveform: View {
    let isPlaying: Bool
    let color: Color
    let bars: Int
    let height: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isPlaying)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2.5) {
                ForEach(0..<bars, id: \.self) { i in
                    let d = Double(i)
                    let level = 0.5 + 0.3 * sin(t * (6.2 + d * 1.1) + d * 1.9) + 0.2 * sin(t * (11 + d * 0.7) + d)
                    Capsule()
                        .fill(color.gradient)
                        .frame(width: 3, height: max(3, height * (isPlaying ? max(0.2, level) : 0.2)))
                }
            }
            .frame(height: height)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isPlaying)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Preview

#Preview("Now Playing Island") {
    NowPlayingIsland {
        List(0..<12, id: \.self) { i in
            Label("Note \(i + 1)", systemImage: "doc.text")
        }
    }
    .toolbar(.hidden, for: .navigationBar)
}
