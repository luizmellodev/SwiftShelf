import SwiftUI

// MARK: - Model

/// One clip in a `ReelsPager`. The "video" is an animated mesh gradient plus an
/// SF Symbol, so the snippet needs no assets — swap `ReelsPagerBackdrop` for your player.
public struct ReelsPagerReel: Identifiable, Hashable {
    public let id: String
    let handle: String
    let caption: String
    let song: String
    let systemImage: String
    /// 3 colors, spread over a 3×3 mesh gradient.
    let colors: [Color]
    let likes: Int
    let comments: Int
    let shares: Int
    /// Clip length in seconds; drives the playback bar.
    let duration: Double

    public init(
        handle: String,
        caption: String,
        song: String,
        systemImage: String,
        colors: [Color],
        likes: Int,
        comments: Int,
        shares: Int,
        duration: Double = 12
    ) {
        precondition(colors.count == 3, "ReelsPagerReel needs 3 colors.")
        self.id = handle + caption
        self.handle = handle
        self.caption = caption
        self.song = song
        self.systemImage = systemImage
        self.colors = colors
        self.likes = likes
        self.comments = comments
        self.shares = shares
        self.duration = duration
    }

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// A heart burst living at the point the user double-tapped.
private struct ReelsPagerBurst: Identifiable {
    let id = UUID()
    let reelID: String
    let location: CGPoint
    let tilt: Double
}

// MARK: - Pager

/// A vertical, full-screen Reels/TikTok feed that snaps one clip per swipe.
/// Double-tap anywhere and a heart bursts out of your fingertip with a ring of
/// particles, the clip is liked and the count rolls up. Includes a side action
/// rail, caption with follow button and a scrolling music ticker.
public struct ReelsPager: View {
    let reels: [ReelsPagerReel]
    var accent: Color
    var onLike: (ReelsPagerReel, Bool) -> Void
    /// Set a point to play a double-tap there on the current reel (for demos,
    /// onboarding hints or UI tests). It's reset to `nil` once handled.
    @Binding var simulatedDoubleTap: CGPoint?

    @State private var currentID: String?
    @State private var liked: Set<String> = []
    @State private var bursts: [ReelsPagerBurst] = []
    @State private var likeHaptic = 0

    public init(
        reels: [ReelsPagerReel],
        accent: Color = Color(red: 1.0, green: 0.19, blue: 0.33),
        simulatedDoubleTap: Binding<CGPoint?> = .constant(nil),
        onLike: @escaping (ReelsPagerReel, Bool) -> Void = { _, _ in }
    ) {
        self.reels = reels
        self.accent = accent
        self._simulatedDoubleTap = simulatedDoubleTap
        self.onLike = onLike
    }

    public var body: some View {
        GeometryReader { proxy in
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(reels) { reel in
                        ReelsPagerPage(
                            reel: reel,
                            isActive: currentID == reel.id,
                            isLiked: liked.contains(reel.id),
                            bursts: bursts.filter { $0.reelID == reel.id },
                            accent: accent,
                            insets: proxy.safeAreaInsets,
                            onDoubleTap: { doubleTap(reel, at: $0) },
                            onToggleLike: { toggleLike(reel) }
                        )
                        .containerRelativeFrame([.horizontal, .vertical])
                        .id(reel.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollIndicators(.hidden)
            .scrollPosition(id: $currentID)
            .ignoresSafeArea()
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .onAppear { if currentID == nil { currentID = reels.first?.id } }
        .onChange(of: simulatedDoubleTap, initial: true) { _, point in
            guard let point, let reel = reels.first(where: { $0.id == currentID }) ?? reels.first else { return }
            doubleTap(reel, at: point)
            simulatedDoubleTap = nil
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: likeHaptic)
        .sensoryFeedback(trigger: currentID) { old, _ in old == nil ? nil : .selection }
    }

    /// Double-tap only ever likes (never unlikes), but always bursts a heart.
    private func doubleTap(_ reel: ReelsPagerReel, at point: CGPoint) {
        let burst = ReelsPagerBurst(reelID: reel.id, location: point, tilt: .random(in: -18...18))
        bursts.append(burst)
        likeHaptic += 1
        if !liked.contains(reel.id) {
            withAnimation(.snappy) { _ = liked.insert(reel.id) }
            onLike(reel, true)
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.3))
            bursts.removeAll { $0.id == burst.id }
        }
    }

    private func toggleLike(_ reel: ReelsPagerReel) {
        withAnimation(.snappy) {
            if liked.contains(reel.id) { liked.remove(reel.id) } else { liked.insert(reel.id) }
        }
        likeHaptic += 1
        onLike(reel, liked.contains(reel.id))
    }
}

// MARK: - Page

private struct ReelsPagerPage: View {
    let reel: ReelsPagerReel
    let isActive: Bool
    let isLiked: Bool
    let bursts: [ReelsPagerBurst]
    let accent: Color
    let insets: EdgeInsets
    let onDoubleTap: (CGPoint) -> Void
    let onToggleLike: () -> Void

    @State private var following = false
    @State private var startedAt = Date()

    private var likeCount: Int { reel.likes + (isLiked ? 1 : 0) }

    var body: some View {
        ZStack(alignment: .bottom) {
            ReelsPagerBackdrop(reel: reel, isActive: isActive)

            LinearGradient(colors: [.black.opacity(0.35), .clear, .clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                .allowsHitTesting(false)

            HStack(alignment: .bottom, spacing: 12) {
                captionBlock
                Spacer(minLength: 0)
                rail
            }
            .padding(.leading, 16)
            .padding(.trailing, 10)
            .padding(.bottom, insets.bottom + 22)

            playbackBar
                .padding(.bottom, insets.bottom + 4)
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { location in onDoubleTap(location) }
        .overlay {
            ZStack {
                ForEach(bursts) { burst in
                    ReelsPagerHeartBurst(tilt: burst.tilt, accent: accent)
                        .position(burst.location)
                }
            }
            .allowsHitTesting(false)
        }
        .onChange(of: isActive) { _, active in if active { startedAt = .now } }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Like") { if !isLiked { onDoubleTap(CGPoint(x: 200, y: 400)) } }
    }

    // MARK: Caption

    private var captionBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ReelsPagerAvatar(handle: reel.handle, colors: reel.colors, size: 34)
                Text(reel.handle)
                    .font(.subheadline.weight(.semibold))
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { following.toggle() }
                } label: {
                    Text(following ? "Following" : "Follow")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background {
                            Capsule()
                                .fill(following ? .white.opacity(0.18) : .clear)
                                .strokeBorder(.white.opacity(following ? 0 : 0.7), lineWidth: 1)
                        }
                }
                .sensoryFeedback(.selection, trigger: following)
            }

            Text(reel.caption)
                .font(.subheadline)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            ReelsPagerMusicTicker(text: reel.song, isActive: isActive)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.3), radius: 6)
    }

    // MARK: Rail

    private var rail: some View {
        VStack(spacing: 18) {
            Button(action: onToggleLike) {
                VStack(spacing: 4) {
                    Image(systemName: isLiked ? "heart.fill" : "heart")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(isLiked ? accent : .white)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: isLiked)
                    Text(likeCount.formatted())
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(likeCount)))
                }
            }
            .accessibilityLabel(isLiked ? "Unlike" : "Like")
            .accessibilityValue("\(likeCount) likes")

            railItem("bubble.right.fill", count: reel.comments, label: "Comments")
            railItem("paperplane.fill", count: reel.shares, label: "Share")

            Image(systemName: "ellipsis")
                .font(.system(size: 20, weight: .bold))
                .frame(height: 24)
                .accessibilityLabel("More")

            ReelsPagerDisc(colors: reel.colors, isActive: isActive)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.25), radius: 6)
        .frame(width: 56)
    }

    private func railItem(_ icon: String, count: Int, label: String) -> some View {
        Button {} label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 26, weight: .semibold))
                Text(count.formatted())
                    .font(.caption.weight(.semibold))
            }
        }
        .accessibilityLabel(label)
        .accessibilityValue("\(count)")
    }

    // MARK: Playback

    private var playbackBar: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isActive)) { context in
            let elapsed = context.date.timeIntervalSince(startedAt)
            let progress = isActive ? elapsed.truncatingRemainder(dividingBy: reel.duration) / reel.duration : 0
            GeometryReader { geo in
                Capsule().fill(.white.opacity(0.25))
                    .overlay(alignment: .leading) {
                        Capsule().fill(.white).frame(width: geo.size.width * progress)
                    }
            }
            .frame(height: 2)
        }
        .padding(.horizontal, 12)
        .accessibilityHidden(true)
    }
}

// MARK: - Heart Burst

private struct ReelsPagerBurstFrame {
    var scale: CGFloat = 0
    var opacity: Double = 0
    var rise: CGFloat = 0
    /// 0 → 1 as particles fly outwards.
    var spread: CGFloat = 0
    var particleOpacity: Double = 0
}

/// Pops a big heart with an overshoot, flings a ring of particles out of it,
/// then floats the heart up and away. Plays once, on appear.
private struct ReelsPagerHeartBurst: View {
    let tilt: Double
    let accent: Color
    @State private var fired = false

    private let particleCount = 12

    var body: some View {
        KeyframeAnimator(initialValue: ReelsPagerBurstFrame(), trigger: fired) { f in
            ZStack {
                ForEach(0..<particleCount, id: \.self) { i in
                    let angle = Double(i) / Double(particleCount) * 2 * .pi + tilt * .pi / 180
                    let distance = CGFloat(62 + (i % 3) * 18)
                    Group {
                        if i.isMultiple(of: 2) {
                            Image(systemName: "heart.fill").font(.system(size: CGFloat(10 + (i % 4) * 2)))
                        } else {
                            Circle().frame(width: 7, height: 7)
                        }
                    }
                    .foregroundStyle(i % 3 == 0 ? Color.white : accent)
                    .scaleEffect(1 - f.spread * 0.5)
                    .offset(x: cos(angle) * distance * f.spread, y: sin(angle) * distance * f.spread)
                    .opacity(f.particleOpacity)
                }

                Image(systemName: "heart.fill")
                    .font(.system(size: 104))
                    .foregroundStyle(
                        LinearGradient(colors: [accent.mix(with: .orange, by: 0.35), accent], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .shadow(color: accent.opacity(0.5), radius: 18)
                    .scaleEffect(f.scale)
                    .rotationEffect(.degrees(tilt))
                    .offset(y: f.rise)
                    .opacity(f.opacity)
            }
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                SpringKeyframe(1.25, duration: 0.18, spring: .snappy)
                SpringKeyframe(1.0, duration: 0.22, spring: .bouncy)
                LinearKeyframe(1.0, duration: 0.35)
                CubicKeyframe(1.35, duration: 0.3)
            }
            KeyframeTrack(\.opacity) {
                LinearKeyframe(1, duration: 0.05)
                LinearKeyframe(1, duration: 0.72)
                CubicKeyframe(0, duration: 0.28)
            }
            KeyframeTrack(\.rise) {
                LinearKeyframe(0, duration: 0.75)
                CubicKeyframe(-90, duration: 0.3)
            }
            KeyframeTrack(\.spread) {
                LinearKeyframe(0, duration: 0.06)
                CubicKeyframe(1, duration: 0.55)
            }
            KeyframeTrack(\.particleOpacity) {
                LinearKeyframe(1, duration: 0.08)
                LinearKeyframe(1, duration: 0.22)
                CubicKeyframe(0, duration: 0.35)
            }
        }
        .onAppear { fired = true }
        .accessibilityHidden(true)
    }
}

// MARK: - Pieces

/// The stand-in "video": a slowly drifting mesh gradient with a breathing symbol.
private struct ReelsPagerBackdrop: View {
    let reel: ReelsPagerReel
    let isActive: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isActive)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let c = reel.colors
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [Float(0.5 + 0.14 * sin(t * 0.7)), Float(0.45 + 0.12 * cos(t * 0.5))], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ],
                colors: [c[0], c[1], c[2], c[1], c[2], c[0], c[2], c[0], c[1]]
            )
            .overlay {
                Image(systemName: reel.systemImage)
                    .font(.system(size: 150, weight: .bold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.white.opacity(0.92))
                    .shadow(color: .white.opacity(0.35), radius: 40)
                    .scaleEffect(1 + 0.04 * sin(t * 1.3))
                    .offset(y: -70)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The song title scrolls forever like a marquee while the reel plays.
private struct ReelsPagerMusicTicker: View {
    let text: String
    let isActive: Bool
    @State private var textWidth: CGFloat = 0

    private let gap: CGFloat = 36
    private let speed: Double = 28

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "music.note")
                .font(.caption.weight(.bold))
            TimelineView(.animation(paused: !isActive)) { context in
                let cycle = Double(textWidth + gap)
                let offset = textWidth > 0 ? -(context.date.timeIntervalSinceReferenceDate * speed).truncatingRemainder(dividingBy: cycle) : 0
                HStack(spacing: gap) {
                    label.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { textWidth = $0 }
                    label
                }
                .offset(x: offset)
            }
            .frame(width: 170, alignment: .leading)
            .clipped()
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.06),
                                       .init(color: .black, location: 0.9), .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Audio: \(text)")
    }

    private var label: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .fixedSize()
    }
}

/// The spinning album disc at the foot of the rail.
private struct ReelsPagerDisc: View {
    let colors: [Color]
    let isActive: Bool

    var body: some View {
        TimelineView(.animation(paused: !isActive)) { context in
            let angle = (context.date.timeIntervalSinceReferenceDate * 60).truncatingRemainder(dividingBy: 360)
            Circle()
                .fill(AngularGradient(colors: [Color(white: 0.12), Color(white: 0.28), Color(white: 0.12), Color(white: 0.24), Color(white: 0.12)], center: .center))
                .overlay {
                    Circle()
                        .fill(LinearGradient(colors: [colors[0], colors[2]], startPoint: .top, endPoint: .bottom))
                        .padding(9)
                }
                .overlay { Image(systemName: "music.note").font(.system(size: 10, weight: .bold)) }
                .frame(width: 38, height: 38)
                .rotationEffect(.degrees(angle))
        }
        .accessibilityHidden(true)
    }
}

private struct ReelsPagerAvatar: View {
    let handle: String
    let colors: [Color]
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(LinearGradient(colors: [colors[0], colors[2]], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                Text(String(handle.drop(while: { $0 == "@" }).prefix(1)).uppercased())
                    .font(.system(size: size * 0.42, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - Sample Data

public extension ReelsPagerReel {
    static let samples: [ReelsPagerReel] = {
        func hsb(_ h: Double, _ s: Double, _ b: Double) -> Color { Color(hue: h, saturation: s, brightness: b) }
        return [
            .init(handle: "maya.moves", caption: "Morning flow before the city wakes up. Day 12 of 30.",
                  song: "Sunday Bloom · Kaito Sato", systemImage: "figure.yoga",
                  colors: [hsb(0.03, 0.6, 0.95), hsb(0.09, 0.5, 0.98), hsb(0.95, 0.45, 0.8)],
                  likes: 24_318, comments: 412, shares: 1_203),
            .init(handle: "leo.outdoors", caption: "Found the quietest lake in the Dolomites. Not telling you where.",
                  song: "Northern Air · Fjell", systemImage: "mountain.2.fill",
                  colors: [hsb(0.52, 0.6, 0.7), hsb(0.58, 0.55, 0.55), hsb(0.46, 0.4, 0.8)],
                  likes: 58_212, comments: 1_096, shares: 3_870),
            .init(handle: "ramen.lab", caption: "48-hour tonkotsu. Worth every single minute.",
                  song: "Low Heat · Mika Ono", systemImage: "flame.fill",
                  colors: [hsb(0.02, 0.8, 0.75), hsb(0.08, 0.8, 0.95), hsb(0.97, 0.65, 0.45)],
                  likes: 13_807, comments: 268, shares: 942),
            .init(handle: "studio.ava", caption: "Bedroom session, one take, no autotune.",
                  song: "Velvet Hours · Ava Rossi", systemImage: "guitars.fill",
                  colors: [hsb(0.62, 0.5, 0.45), hsb(0.7, 0.35, 0.6), hsb(0.08, 0.45, 0.85)],
                  likes: 9_644, comments: 187, shares: 455),
            .init(handle: "noahskates", caption: "Finally landed it after 200 tries.",
                  song: "Concrete Waves · The Grinds", systemImage: "figure.skateboarding",
                  colors: [hsb(0.14, 0.6, 0.95), hsb(0.1, 0.4, 0.7), hsb(0.55, 0.3, 0.6)],
                  likes: 77_120, comments: 2_314, shares: 6_051),
        ]
    }()
}

// MARK: - Preview

#Preview("Reels Pager") {
    @Previewable @State var tap: CGPoint?
    ReelsPager(reels: ReelsPagerReel.samples, simulatedDoubleTap: $tap)
        .task {
            try? await Task.sleep(for: .seconds(0.6))
            tap = CGPoint(x: 220, y: 420)
        }
}
