import SwiftUI

// MARK: - Model

/// One time-synced line of a `LyricsScroller`.
public struct LyricsScrollerLine: Identifiable, Equatable {
    public let id: Int
    /// When the line starts, in seconds from the beginning of the track.
    public let time: TimeInterval
    public let text: String

    public init(id: Int, time: TimeInterval, text: String) {
        self.id = id
        self.time = time
        self.text = text
    }
}

/// A track with time-synced lyrics. Artwork and background come from a
/// 3×3 mesh palette, so no image assets are needed.
public struct LyricsScrollerSong {
    public let title: String
    public let artist: String
    public let duration: TimeInterval
    /// 9 colors for the animated 3×3 mesh background.
    public let colors: [Color]
    public let lines: [LyricsScrollerLine]

    public init(title: String, artist: String, duration: TimeInterval, colors: [Color], lines: [(TimeInterval, String)]) {
        precondition(colors.count == 9, "LyricsScrollerSong needs 9 colors (3×3 mesh).")
        self.title = title
        self.artist = artist
        self.duration = duration
        self.colors = colors
        self.lines = lines.enumerated().map { LyricsScrollerLine(id: $0.offset, time: $0.element.0, text: $0.element.1) }
    }

    public static let sample = LyricsScrollerSong(
        title: "Windows Down",
        artist: "The Late Arrivals",
        duration: 34,
        colors: [
            Color(red: 0.32, green: 0.08, blue: 0.24), Color(red: 0.62, green: 0.16, blue: 0.30), Color(red: 0.86, green: 0.36, blue: 0.24),
            Color(red: 0.20, green: 0.07, blue: 0.30), Color(red: 0.52, green: 0.12, blue: 0.38), Color(red: 0.92, green: 0.52, blue: 0.30),
            Color(red: 0.08, green: 0.05, blue: 0.20), Color(red: 0.28, green: 0.08, blue: 0.34), Color(red: 0.64, green: 0.22, blue: 0.32),
        ],
        lines: [
            (0.4, "Streetlights hum a quiet tune"),
            (2.6, "We drive with all the windows down"),
            (4.8, "Your hand is drawing on the moon"),
            (7.0, "Above the sleeping edge of town"),
            (9.4, "And every red light turns to gold"),
            (11.8, "And every mile's a story told"),
            (14.4, "Hold on, the night is young"),
            (16.8, "Hold on, we've just begun"),
            (19.2, "Turn it up and let it run"),
            (21.8, "Till the morning finds the sun"),
            (24.6, "Streetlights fade, the radio low"),
            (27.2, "Still singing every word we know"),
            (30.0, "Windows down"),
        ]
    )

    public static let samples: [LyricsScrollerSong] = [sample]
}

// MARK: - Lyrics Scroller

/// A full-screen, time-synced lyrics view over a slowly drifting mesh
/// gradient. The current line is large and bright and fills word by word;
/// every other line dims and blurs with its distance from it. As playback
/// advances, the list springs the new line into a fixed focus position
/// (via `ScrollPosition`). Tap any line to seek there.
public struct LyricsScroller: View {
    let song: LyricsScrollerSong
    var autoplay: Bool
    var loops: Bool
    /// Where the current line rests, as a unit point of the lyrics viewport.
    var focusAnchor: UnitPoint
    let onSeek: (TimeInterval) -> Void

    @State private var elapsed: TimeInterval = 0
    @State private var isPlaying = false
    @State private var position = ScrollPosition(idType: Int.self)
    @State private var clock: Task<Void, Never>?
    @State private var seekCount = 0
    @State private var scrubbing: Double?

    public init(
        song: LyricsScrollerSong = .sample,
        autoplay: Bool = true,
        loops: Bool = false,
        focusAnchor: UnitPoint = UnitPoint(x: 0.5, y: 0.28),
        onSeek: @escaping (TimeInterval) -> Void = { _ in }
    ) {
        self.song = song
        self.autoplay = autoplay
        self.loops = loops
        self.focusAnchor = focusAnchor
        self.onSeek = onSeek
    }

    private var currentIndex: Int {
        song.lines.lastIndex { $0.time <= elapsed } ?? 0
    }

    /// 0…1 progress through the current line, used for the word-by-word fill.
    private func lineProgress(_ index: Int) -> Double {
        guard song.lines.indices.contains(index) else { return 0 }
        let start = song.lines[index].time
        let end = index + 1 < song.lines.count ? song.lines[index + 1].time : song.duration
        // Finish the fill a little before the next line starts.
        return min(max((elapsed - start) / max((end - start) * 0.8, 0.1), 0), 1)
    }

    public var body: some View {
        VStack(spacing: 0) {
            header
            lyrics
            controls
        }
        .background { LyricsScrollerBackground(colors: song.colors, isPlaying: isPlaying) }
        .environment(\.colorScheme, .dark)
        .onAppear {
            position.scrollTo(id: song.lines[currentIndex].id, anchor: focusAnchor)
            if autoplay && !isPlaying { play() }
        }
        .onDisappear { clock?.cancel() }
        .onChange(of: currentIndex) { _, index in
            withAnimation(.spring(response: 0.7, dampingFraction: 0.86)) {
                position.scrollTo(id: song.lines[index].id, anchor: focusAnchor)
            }
        }
        .sensoryFeedback(.selection, trigger: seekCount)
        .sensoryFeedback(.impact(weight: .light), trigger: isPlaying)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 12) {
            MeshGradient(width: 3, height: 3, points: LyricsScrollerBackground.restPoints, colors: song.colors)
                .overlay {
                    Image(systemName: "waveform")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(song.title).font(.headline)
                Text(song.artist).font(.subheadline).foregroundStyle(.white.opacity(0.6))
            }
            .accessibilityElement(children: .combine)

            Spacer()

            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .bold))
                .frame(width: 32, height: 32)
                .background(.white.opacity(0.14), in: Circle())
                .accessibilityLabel("More")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .padding(.top, 16)
        .padding(.bottom, 4)
    }

    // MARK: Lyrics

    private var lyrics: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                ForEach(Array(song.lines.enumerated()), id: \.element.id) { index, line in
                    let distance = abs(index - currentIndex)
                    let isCurrent = distance == 0
                    LyricsScrollerLineText(text: line.text, progress: isCurrent ? lineProgress(index) : nil)
                        .scaleEffect(isCurrent ? 1 : 0.94, anchor: .leading)
                        .opacity(isCurrent ? 1 : max(0.16, 0.5 - Double(distance) * 0.07))
                        .blur(radius: isCurrent ? 0 : min(Double(distance) * 1.2, 6))
                        .animation(.spring(response: 0.55, dampingFraction: 0.82), value: currentIndex)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture { seek(to: line.time) }
                        .id(line.id)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(line.text)
                        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
                        .accessibilityHint("Plays from this line")
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 28)
        }
        .scrollPosition($position, anchor: focusAnchor)
        .contentMargins(.top, 90, for: .scrollContent)
        .contentMargins(.bottom, 380, for: .scrollContent)
        .scrollIndicators(.hidden)
        .mask {
            LinearGradient(
                stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12),
                        .init(color: .black, location: 0.82), .init(color: .clear, location: 1)],
                startPoint: .top, endPoint: .bottom
            )
        }
    }

    // MARK: Controls

    private var controls: some View {
        let shown = scrubbing ?? elapsed
        let fraction = min(max(shown / song.duration, 0), 1)
        return VStack(spacing: 12) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.2))
                    Capsule().fill(.white.opacity(0.9)).frame(width: proxy.size.width * fraction)
                }
                .frame(height: scrubbing == nil ? 5 : 9)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            scrubbing = min(max(value.location.x / proxy.size.width, 0), 1) * song.duration
                        }
                        .onEnded { _ in
                            if let target = scrubbing { seek(to: target) }
                            scrubbing = nil
                        }
                )
                .animation(.spring(response: 0.3, dampingFraction: 0.75), value: scrubbing == nil)
            }
            .frame(height: 20)
            .accessibilityElement()
            .accessibilityLabel("Playback position")
            .accessibilityValue("\(Self.format(shown)) of \(Self.format(song.duration))")
            .accessibilityAdjustableAction { direction in
                seek(to: elapsed + (direction == .increment ? 5 : -5))
            }

            HStack {
                Text(Self.format(shown))
                Spacer()
                Text("-" + Self.format(song.duration - shown))
            }
            .font(.caption.monospacedDigit().weight(.medium))
            .foregroundStyle(.white.opacity(0.6))

            HStack(spacing: 48) {
                Button { seek(to: song.lines[max(currentIndex - 1, 0)].time) } label: {
                    Image(systemName: "backward.fill").font(.system(size: 26))
                }
                .accessibilityLabel("Previous line")

                Button(action: togglePlay) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 40))
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 52, height: 52)
                }
                .accessibilityLabel(isPlaying ? "Pause" : "Play")

                Button { seek(to: song.lines[min(currentIndex + 1, song.lines.count - 1)].time) } label: {
                    Image(systemName: "forward.fill").font(.system(size: 26))
                }
                .accessibilityLabel("Next line")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .padding(.top, 2)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 20)
    }

    // MARK: Playback clock

    private func togglePlay() {
        if isPlaying {
            clock?.cancel()
            isPlaying = false
        } else {
            play()
        }
    }

    private func play() {
        if elapsed >= song.duration { elapsed = 0 }
        isPlaying = true
        clock?.cancel()
        clock = Task { @MainActor in
            var last = Date.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                let now = Date.now
                elapsed = min(song.duration, elapsed + now.timeIntervalSince(last))
                last = now
                if elapsed >= song.duration {
                    if loops {
                        elapsed = 0
                    } else {
                        isPlaying = false
                        return
                    }
                }
            }
        }
    }

    private func seek(to time: TimeInterval) {
        elapsed = min(max(time, 0), song.duration)
        seekCount += 1
        onSeek(elapsed)
        if !isPlaying { play() }
    }

    static func format(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded(.down)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

// MARK: - Line

/// A lyric line. When `progress` is set it's the current line: words light
/// up one by one as progress goes 0 → 1.
private struct LyricsScrollerLineText: View {
    let text: String
    let progress: Double?

    var body: some View {
        let words = text.split(separator: " ").map(String.init)
        let lit = progress.map { min(words.count, Int($0 * Double(words.count)) + 1) } ?? words.count

        var line = Text("")
        for (index, word) in words.enumerated() {
            let piece = Text(index < words.count - 1 ? word + " " : word)
                .foregroundStyle(index < lit ? Color.white : Color.white.opacity(0.42))
            line = Text("\(line)\(piece)")
        }
        return line
            .font(.system(size: 32, weight: .bold))
            .lineSpacing(2)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .animation(.easeOut(duration: 0.25), value: lit)
    }
}

// MARK: - Background

/// A 3×3 mesh whose inner points drift on slow sine waves while playing.
private struct LyricsScrollerBackground: View {
    let colors: [Color]
    let isPlaying: Bool

    static let restPoints: [SIMD2<Float>] = [
        SIMD2(0, 0), SIMD2(0.5, 0), SIMD2(1, 0),
        SIMD2(0, 0.5), SIMD2(0.5, 0.5), SIMD2(1, 0.5),
        SIMD2(0, 1), SIMD2(0.5, 1), SIMD2(1, 1),
    ]

    var body: some View {
        TimelineView(.animation(paused: !isPlaying)) { context in
            MeshGradient(width: 3, height: 3, points: points(context.date.timeIntervalSinceReferenceDate), colors: colors)
        }
        .overlay(Color.black.opacity(0.28))
        .ignoresSafeArea()
    }

    private func points(_ t: Double) -> [SIMD2<Float>] {
        func wave(_ speed: Double, _ phase: Double, _ amplitude: Double) -> Float {
            Float(sin(t * speed + phase) * amplitude)
        }
        return [
            SIMD2(0, 0), SIMD2(0.5 + wave(0.5, 0, 0.2), 0), SIMD2(1, 0),
            SIMD2(0, 0.5 + wave(0.4, 1, 0.2)), SIMD2(0.5 + wave(0.6, 2, 0.22), 0.5 + wave(0.7, 3, 0.22)), SIMD2(1, 0.5 + wave(0.45, 4, 0.2)),
            SIMD2(0, 1), SIMD2(0.5 + wave(0.55, 5, 0.2), 1), SIMD2(1, 1),
        ]
    }
}

// MARK: - Preview

#Preview("Lyrics Scroller") {
    LyricsScroller()
}
