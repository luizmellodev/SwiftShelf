import SwiftUI

// MARK: - Model

/// One song in the queue. Artwork is a mesh gradient plus an SF Symbol, so the
/// snippet needs no image assets: swap `MusicPlayerTabBarArtwork` for your own image view.
public struct MusicPlayerTabBarTrack: Identifiable, Hashable {
    public let id: String
    public let title: String
    public let artist: String
    public let systemImage: String
    /// 3 colors: they paint the artwork and tint the full-screen player.
    public let colors: [Color]
    public let duration: TimeInterval

    public init(title: String, artist: String, systemImage: String, colors: [Color], duration: TimeInterval) {
        precondition(colors.count == 3, "MusicPlayerTabBarTrack needs 3 colors.")
        self.id = title + artist
        self.title = title
        self.artist = artist
        self.systemImage = systemImage
        self.colors = colors
        self.duration = duration
    }

    /// The 3 colors spread over a 3×3 mesh.
    var meshColors: [Color] {
        let a = colors[0], b = colors[1], c = colors[2]
        return [a, b, c, b, c, a, c, a, b]
    }
}

public struct MusicPlayerTabBarTab: Identifiable, Hashable {
    public let id: String
    public let title: String
    public let systemImage: String

    public init(title: String, systemImage: String) {
        self.id = title
        self.title = title
        self.systemImage = systemImage
    }
}

// MARK: - Shell

/// A music-app shell in the iOS 26 Liquid Glass style: your tab content, a floating
/// glass tab bar capsule with a sliding selection pill, and a glass mini player
/// capsule floating just above it. Content scrolls underneath and shows through.
/// On iOS 18-25 the glass falls back to a thin material with a hairline and shadow.
///
/// Scrolling behaves like Apple Music on iOS 26: scroll the content down and the tab
/// bar minimizes into a compact glass circle holding only the selected tab's icon at
/// the bottom-leading edge, while the mini player slides down into the same row as a
/// slimmer capsule beside it. Scroll up (or reach the top) and both spring back.
/// The mini player is one view whose frame is animated between the two spots, never
/// two cross-faded copies; on iOS 26 both glass shapes share a `GlassEffectContainer`
/// so they melt into each other as they pass. Tapping the circle restores the bar.
/// To feed scrolling in, attach `.musicPlayerTabBarScrollTracking()` to the
/// `ScrollView` inside your tab content.
///
/// Tapping the mini player (floating or inline) grows it into a full-screen player
/// inside the same view tree (no sheet): every frame is interpolated between the
/// mini layout and the full layout, so the thumbnail swells continuously into the
/// big artwork and the background floods with the artwork's colors. Drag the player
/// down and the same interpolation runs in reverse under your finger; let go past
/// the threshold and it springs back into wherever the mini player came from.
public struct MusicPlayerTabBar<Content: View>: View {
    let tabs: [MusicPlayerTabBarTab]
    let tracks: [MusicPlayerTabBarTrack]
    var tint: Color
    var expandedBinding: Binding<Bool>?
    var minimizedBinding: Binding<Bool>?
    let content: (Int) -> Content

    @State private var localExpanded = false
    @State private var localMinimized = false
    @State private var selectedTab = 0
    /// Per-tab counters that re-trigger the symbol bounce.
    @State private var bounces: [Int: Int] = [:]
    @State private var trackIndex = 0
    @State private var isPlaying = true
    @State private var elapsed: TimeInterval = 48
    @State private var volume: Double = 0.62
    @State private var isScrubbing = false
    /// How far the full player is being dragged down, in points.
    @State private var drag: CGFloat = 0
    @State private var insets = EdgeInsets()
    /// The scroll offset where the current scroll direction started.
    @State private var scrollAnchor: CGFloat = 0
    @Namespace private var tabNamespace
    @Namespace private var glassNamespace

    private let miniHeight: CGFloat = 56
    private let barHeight: CGFloat = 62
    /// Height of the minimized row: the tab circle and the inline mini player.
    private let rowHeight: CGFloat = 48
    private let sideInset: CGFloat = 16
    private let dismissThreshold: CGFloat = 130
    /// Points of travel in one direction before the bar minimizes or restores.
    private let scrollThreshold: CGFloat = 28
    private let expandSpring = Animation.spring(response: 0.52, dampingFraction: 0.86)
    private let minimizeSpring = Animation.spring(response: 0.5, dampingFraction: 0.82)

    /// - Parameters:
    ///   - isExpanded: Optional binding to open or close the full player from outside.
    ///   - isMinimized: Optional binding to read or set the minimized (inline) state from outside.
    ///   - content: The screen for the selected tab index. Add `.musicPlayerTabBarScrollTracking()` to its `ScrollView`.
    public init(
        tabs: [MusicPlayerTabBarTab] = MusicPlayerTabBarTab.samples,
        tracks: [MusicPlayerTabBarTrack] = MusicPlayerTabBarTrack.samples,
        tint: Color = Color(red: 0.0, green: 0.6, blue: 0.62),
        isExpanded: Binding<Bool>? = nil,
        isMinimized: Binding<Bool>? = nil,
        @ViewBuilder content: @escaping (Int) -> Content
    ) {
        precondition(!tracks.isEmpty && !tabs.isEmpty, "MusicPlayerTabBar needs at least one tab and one track.")
        self.tabs = tabs
        self.tracks = tracks
        self.tint = tint
        self.expandedBinding = isExpanded
        self.minimizedBinding = isMinimized
        self.content = content
    }

    private var isExpanded: Bool { expandedBinding?.wrappedValue ?? localExpanded }
    private var isMinimized: Bool { minimizedBinding?.wrappedValue ?? localMinimized }
    private var track: MusicPlayerTabBarTrack { tracks[trackIndex % tracks.count] }
    private var fraction: Double { min(max(elapsed / track.duration, 0), 1) }

    public var body: some View {
        Color.clear
            .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { insets = $0 }
            .overlay {
                GeometryReader { geo in
                    let l = layout(in: geo.size)
                    let M = MusicPlayerTabBarMath.self
                    ZStack(alignment: .topLeading) {
                        content(selectedTab)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .safeAreaPadding(.top, insets.top)
                            // Content scrolls under the glass, but its end stops above the
                            // resting mini player (fixed, so minimizing never shifts the scroll).
                            .safeAreaPadding(.bottom, geo.size.height - l.restingMini.minY + 8)
                            .environment(\.musicPlayerTabBarScrollHandler, MusicPlayerTabBarScrollHandler { handleScroll($0) })

                        // Only glass shapes (and the tab bar, whose content its own glass wraps)
                        // go inside the container. A container composites its glass on top of
                        // any plain sibling views, so the mini player's controls and artwork are
                        // drawn in a separate layer above it to stay crisp.
                        MusicPlayerTabBarGlassGroup(spacing: 10) {
                            ZStack(alignment: .topLeading) {
                                // The bar sinks away as the player takes over the screen.
                                tabBar(l)
                                    .offset(x: l.tabBar.minX, y: M.mix(l.tabBar.minY, geo.size.height + 10, l.progress))
                                    .opacity(Double(1 - l.progress * 0.6))

                                // The mini player's glass capsule, morphing between its two spots.
                                Color.clear
                                    .modifier(MusicPlayerTabBarGlass(shape: RoundedRectangle(cornerRadius: l.radius, style: .continuous), id: "mini", namespace: glassNamespace))
                                    .frame(width: l.container.width, height: l.container.height)
                                    .offset(x: l.container.minX, y: l.container.minY)
                                    .opacity(isExpanded ? 0 : 1)
                                    .allowsHitTesting(false)
                            }
                            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                        }

                        player(l, size: geo.size)
                    }
                    .animation(expandSpring, value: isExpanded)
                    .animation(minimizeSpring, value: isMinimized)
                }
                .ignoresSafeArea()
            }
            .task(id: isPlaying) { await tick() }
            .sensoryFeedback(.impact(weight: .medium), trigger: isExpanded)
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: isMinimized)
            .sensoryFeedback(.selection, trigger: selectedTab)
            .sensoryFeedback(.impact(weight: .light), trigger: isPlaying)
            .sensoryFeedback(.impact(flexibility: .soft), trigger: drag > dismissThreshold) { _, crossed in crossed }
            .sensoryFeedback(.selection, trigger: trackIndex)
    }

    // MARK: Layout

    /// Every rect of both morphs: resting vs minimized (by `isMinimized`, animated
    /// with a spring) and mini vs full (by `progress`: 0 = mini, 1 = full).
    private func layout(in size: CGSize) -> MusicPlayerTabBarLayout {
        // Both capsules float inset from the edges, the bar just above the home indicator.
        let barBottom = max(insets.bottom - 12, 14)
        let fullBar = CGRect(x: sideInset, y: size.height - barBottom - barHeight, width: size.width - sideInset * 2, height: barHeight)
        let restingMini = CGRect(x: sideInset, y: fullBar.minY - 8 - miniHeight, width: fullBar.width, height: miniHeight)
        // Minimized: one row along the bottom edge, circle first, mini player filling the rest.
        let rowY = size.height - barBottom - rowHeight
        let circle = CGRect(x: sideInset, y: rowY, width: rowHeight, height: rowHeight)
        let inlineMini = CGRect(x: circle.maxX + 10, y: rowY, width: size.width - sideInset - circle.maxX - 10, height: rowHeight)

        let tabBar = isMinimized ? circle : fullBar
        let mini = isMinimized ? inlineMini : restingMini
        let full = CGRect(origin: .zero, size: size)
        // Dragging by `mini.minY` points takes the player all the way home, so its top edge tracks the finger.
        let travel = max(mini.minY, 1)
        let progress: CGFloat = isExpanded ? 1 - min(max(drag, 0) / travel, 1) : 0

        let slotSide = max(min(size.width - 64, size.height * 0.42), 60)
        let slot = CGRect(x: (size.width - slotSide) / 2, y: insets.top + 40, width: slotSide, height: slotSide)
        // Paused artwork steps back a little, like a record lifting off.
        let inset = isPlaying ? 0 : slotSide * 0.09
        let bigArt = slot.insetBy(dx: inset, dy: inset)
        let artInset: CGFloat = isMinimized ? 7 : 8
        let miniArt = CGRect(x: mini.minX + artInset, y: mini.minY + artInset, width: mini.height - artInset * 2, height: mini.height - artInset * 2)

        let M = MusicPlayerTabBarMath.self
        let radius = drag > 0 ? M.mix(mini.height / 2, 44, progress) : M.mix(mini.height / 2, 0, progress)
        return MusicPlayerTabBarLayout(
            mini: mini,
            restingMini: restingMini,
            slot: slot,
            container: M.mix(mini, full, progress),
            art: M.mix(miniArt, bigArt, progress),
            artRadius: M.mix(isMinimized ? 8 : 10, 16, progress),
            radius: radius,
            tabBar: tabBar,
            progress: progress
        )
    }

    // MARK: Scroll

    /// Direction with hysteresis measured from the last turning point, so jitter and
    /// the rubber-band bounce at either end never make the bar flicker.
    private func handleScroll(_ metrics: MusicPlayerTabBarScrollMetrics) {
        guard !isExpanded else { return }
        let y = min(max(metrics.offset, 0), metrics.maxOffset)
        if metrics.offset <= 6 {
            setMinimized(false)
            scrollAnchor = y
            return
        }
        if isMinimized {
            scrollAnchor = max(scrollAnchor, y)            // deepest point while minimized
            if scrollAnchor - y > scrollThreshold {
                setMinimized(false)
                scrollAnchor = y
            }
        } else {
            scrollAnchor = min(scrollAnchor, y)            // shallowest point while resting
            if y - scrollAnchor > scrollThreshold {
                setMinimized(true)
                scrollAnchor = y
            }
        }
    }

    // MARK: Player

    private func player(_ l: MusicPlayerTabBarLayout, size: CGSize) -> some View {
        let dragFade = 1 - min(max(drag, 0) / 260, 1)

        return ZStack(alignment: .topLeading) {
            // Surface: the docked glass capsule is drawn below (in the glass container);
            // here the artwork's colors flood in when open.
            ZStack {
                MusicPlayerTabBarBackdrop(track: track)
                    .clipShape(RoundedRectangle(cornerRadius: l.radius, style: .continuous))
                    .shadow(color: .black.opacity(0.25 * (1 - l.progress)), radius: 18, y: 6)
                    .opacity(isExpanded ? 1 : 0)
            }
            .frame(width: l.container.width, height: l.container.height)
            .offset(x: l.container.minX, y: l.container.minY)

            miniControls(height: l.mini.height)
                .frame(width: l.container.width, height: l.mini.height)
                .offset(x: l.container.minX, y: l.container.minY)
                .opacity(isExpanded ? 0 : 1)
                .animation(isExpanded ? .easeOut(duration: 0.12) : .easeIn(duration: 0.25).delay(0.15), value: isExpanded)
                .allowsHitTesting(!isExpanded)

            fullControls(l, size: size)
                .frame(width: size.width, height: size.height, alignment: .top)
                .offset(y: l.container.minY)
                .opacity(isExpanded ? dragFade : 0)
                .animation(isExpanded ? .easeOut(duration: 0.3).delay(0.12) : .easeOut(duration: 0.12), value: isExpanded)
                .allowsHitTesting(isExpanded)

            // The artwork lives outside both layouts and flies between them.
            MusicPlayerTabBarArtwork(track: track, cornerRadius: l.artRadius)
                .shadow(color: .black.opacity(0.32 * l.progress), radius: 26 * l.progress, y: 14 * l.progress)
                .frame(width: l.art.width, height: l.art.height)
                .offset(x: l.art.minX, y: l.art.minY)
                .animation(.spring(response: 0.45, dampingFraction: 0.62), value: isPlaying)
                .allowsHitTesting(false)
        }
        // Child gestures (buttons, sliders) win over this drag.
        .gesture(collapseDrag, including: isExpanded ? .all : .subviews)
        .accessibilityAction(.escape) { collapse() }
    }

    private var collapseDrag: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                guard isExpanded, value.translation.height > 0,
                      drag > 0 || abs(value.translation.height) > abs(value.translation.width) else { return }
                drag = value.translation.height
            }
            .onEnded { value in
                guard isExpanded else { return }
                if drag > dismissThreshold || value.predictedEndTranslation.height > 420 {
                    collapse()
                } else {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) { drag = 0 }
                }
            }
    }

    // MARK: Mini player

    /// Inline (minimized) it slims down to artwork, title and play/pause.
    private func miniControls(height: CGFloat) -> some View {
        let inline = isMinimized
        return HStack(spacing: inline ? 10 : 12) {
            // Room for the artwork, which is drawn above this layer.
            Color.clear.frame(width: height - (inline ? 14 : 16), height: height - (inline ? 14 : 16))

            VStack(alignment: .leading, spacing: 1) {
                Text(track.title)
                    .font(inline ? .footnote.weight(.semibold) : .subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                if !inline {
                    Text(track.artist)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .transition(.opacity)
                }
            }
            .lineLimit(1)
            .contentTransition(.opacity)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: togglePlay) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 38, height: 38)
                    .overlay {
                        // Playback progress as a thin tinted ring around the play button.
                        Circle().stroke(Color.primary.opacity(0.1), lineWidth: 2.5)
                            .padding(3)
                        Circle().trim(from: 0, to: fraction)
                            .stroke(tint, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .padding(3)
                    }
            }
            .accessibilityLabel(isPlaying ? "Pause" : "Play")
            .accessibilityValue("\(Int(fraction * 100)) percent played")

            if !inline {
                Button(action: next) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 38, height: 38)
                }
                .accessibilityLabel("Next track")
                .transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        }
        .buttonStyle(MusicPlayerTabBarPressStyle(highlight: .primary))
        .foregroundStyle(.primary)
        .padding(.leading, inline ? 7 : 8)
        .padding(.trailing, inline ? 5 : 10)
        .frame(height: height)
        .contentShape(Capsule())
        .onTapGesture(perform: expand)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Now playing, \(track.title) by \(track.artist)")
        .accessibilityHint("Opens the full player")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Open player", expand)
    }

    // MARK: Full player

    private func fullControls(_ l: MusicPlayerTabBarLayout, size: CGSize) -> some View {
        VStack(spacing: 0) {
            Button(action: collapse) {
                Capsule()
                    .fill(.white.opacity(0.45))
                    .frame(width: 38, height: 5)
                    .frame(width: 80, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, insets.top + 2)
            .accessibilityLabel("Collapse player")

            // Room for the artwork, which is drawn above this layer.
            Color.clear.frame(height: max(l.slot.maxY - (insets.top + 26) + 30, 0))

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.title3.weight(.bold))
                    Text(track.artist)
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.62))
                }
                .lineLimit(1)
                .contentTransition(.opacity)
                .frame(maxWidth: .infinity, alignment: .leading)

                roundIcon("star", label: "Favorite")
                roundIcon("ellipsis", label: "More")
            }

            VStack(spacing: 6) {
                MusicPlayerTabBarSlider(
                    value: Binding(get: { fraction }, set: { elapsed = $0 * track.duration }),
                    label: "Playback position",
                    valueText: "\(time(elapsed)) of \(time(track.duration))"
                ) { editing in isScrubbing = editing }

                HStack {
                    Text(time(elapsed))
                    Spacer()
                    Text("-" + time(track.duration - elapsed))
                }
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white.opacity(isScrubbing ? 0.9 : 0.55))
                .accessibilityHidden(true)
            }
            .padding(.top, 20)

            HStack {
                transportButton("backward.fill", size: 30, label: "Previous track", action: previous)
                Spacer()
                Button(action: togglePlay) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 46))
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 84, height: 84)
                }
                .accessibilityLabel(isPlaying ? "Pause" : "Play")
                Spacer()
                transportButton("forward.fill", size: 30, label: "Next track", action: next)
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)

            HStack(spacing: 12) {
                Image(systemName: "speaker.fill").font(.caption)
                MusicPlayerTabBarSlider(value: $volume, label: "Volume", valueText: "\(Int(volume * 100)) percent")
                Image(systemName: "speaker.wave.3.fill").font(.caption)
            }
            .foregroundStyle(.white.opacity(0.6))
            .padding(.top, 14)

            Spacer(minLength: 8)

            HStack {
                roundIcon("quote.bubble", label: "Lyrics", plain: true)
                Spacer()
                roundIcon("airplay.audio", label: "Output device", plain: true)
                Spacer()
                roundIcon("list.bullet", label: "Up next", plain: true)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, max(insets.bottom, 12) + 6)
        }
        .padding(.horizontal, 30)
        .foregroundStyle(.white)
        .buttonStyle(MusicPlayerTabBarPressStyle(highlight: .white))
    }

    private func transportButton(_ symbol: String, size: CGFloat, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .frame(width: 64, height: 64)
        }
        .accessibilityLabel(label)
    }

    private func roundIcon(_ symbol: String, label: String, plain: Bool = false) -> some View {
        Button {} label: {
            Image(systemName: symbol)
                .font(.system(size: plain ? 19 : 15, weight: .semibold))
                .foregroundStyle(.white.opacity(plain ? 0.65 : 1))
                .frame(width: plain ? 44 : 30, height: plain ? 44 : 30)
                .background(Circle().fill(.white.opacity(plain ? 0 : 0.16)))
        }
        .accessibilityLabel(label)
    }

    // MARK: Tab bar

    /// One glass shape at every size. Resting, it is the full capsule with a sliding
    /// selection pill; minimized, its frame pulls in to a circle at the leading edge
    /// that holds only the selected tab's icon, and tapping it restores the bar.
    private func tabBar(_ l: MusicPlayerTabBarLayout) -> some View {
        let minimized = isMinimized
        let selected = tabs[min(selectedTab, tabs.count - 1)]
        return ZStack {
            HStack(spacing: 0) {
                ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                    tabButton(tab, index: index)
                }
            }
            .padding(4)
            // Keeps its full width while the shape shrinks, so labels never squash; it just fades.
            .frame(width: l.restingMini.width, height: barHeight)
            .frame(width: l.tabBar.width, height: l.tabBar.height, alignment: .leading)
            .clipShape(Capsule())
            .opacity(minimized ? 0 : 1)
            .animation(minimized ? .easeOut(duration: 0.14) : .easeIn(duration: 0.22).delay(0.12), value: minimized)
            .allowsHitTesting(!minimized)
            .accessibilityHidden(minimized)

            Button(action: restore) {
                Image(systemName: selected.systemImage)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: l.tabBar.width, height: l.tabBar.height)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .opacity(minimized ? 1 : 0)
            .scaleEffect(minimized ? 1 : 0.6)
            .animation(minimized ? .spring(response: 0.4, dampingFraction: 0.7).delay(0.1) : .easeOut(duration: 0.12), value: minimized)
            .allowsHitTesting(minimized)
            .accessibilityHidden(!minimized)
            .accessibilityLabel("\(selected.title) tab")
            .accessibilityHint("Shows all tabs")
        }
        .frame(width: l.tabBar.width, height: l.tabBar.height)
        .modifier(MusicPlayerTabBarGlass(shape: Capsule(), interactive: true, id: "tabs", namespace: glassNamespace))
    }

    private func tabButton(_ tab: MusicPlayerTabBarTab, index: Int) -> some View {
        let selected = selectedTab == index
        return Button { select(index) } label: {
            VStack(spacing: 2) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 19, weight: .medium))
                    .symbolEffect(.bounce.down, value: bounces[index, default: 0])
                    .frame(height: 26)
                Text(tab.title)
                    .font(.system(size: 10, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? tint : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: barHeight - 8)
            .background {
                if selected {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                        .matchedGeometryEffect(id: "indicator", in: tabNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Actions

    private func setExpanded(_ value: Bool) {
        if let expandedBinding { expandedBinding.wrappedValue = value } else { localExpanded = value }
    }

    private func setMinimized(_ value: Bool) {
        guard value != isMinimized else { return }
        withAnimation(minimizeSpring) {
            if let minimizedBinding { minimizedBinding.wrappedValue = value } else { localMinimized = value }
        }
    }

    /// Tapping the compact circle brings the full bar (and the floating mini player) back.
    private func restore() {
        bounces[selectedTab, default: 0] += 1
        setMinimized(false)
    }

    private func expand() {
        guard !isExpanded else { return }
        withAnimation(expandSpring) {
            drag = 0
            setExpanded(true)
        }
    }

    private func collapse() {
        withAnimation(expandSpring) {
            setExpanded(false)
            drag = 0
        }
    }

    private func select(_ index: Int) {
        bounces[index, default: 0] += 1
        guard index != selectedTab else { return }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) { selectedTab = index }
        scrollAnchor = 0
    }

    private func togglePlay() {
        isPlaying.toggle()
    }

    private func next() {
        withAnimation(.smooth(duration: 0.45)) {
            trackIndex = (trackIndex + 1) % tracks.count
            elapsed = 0
        }
    }

    private func previous() {
        withAnimation(.smooth(duration: 0.45)) {
            if elapsed > 3 {
                elapsed = 0
            } else {
                trackIndex = (trackIndex - 1 + tracks.count) % tracks.count
                elapsed = 0
            }
        }
    }

    /// Advances the playhead while playing (paused during scrubbing).
    private func tick() async {
        while isPlaying, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(250))
            guard isPlaying, !isScrubbing else { continue }
            elapsed += 0.25
            if elapsed >= track.duration { next() }
        }
    }

    private func time(_ seconds: TimeInterval) -> String {
        let s = max(Int(seconds.rounded(.down)), 0)
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

public extension MusicPlayerTabBar {
    /// Convenience init with the sample tabs and queue.
    init(isExpanded: Binding<Bool>? = nil, isMinimized: Binding<Bool>? = nil, @ViewBuilder content: @escaping (Int) -> Content) {
        self.init(tabs: MusicPlayerTabBarTab.samples, tracks: MusicPlayerTabBarTrack.samples, isExpanded: isExpanded, isMinimized: isMinimized, content: content)
    }
}

// MARK: - Artwork

/// Square cover art: a mesh gradient with a symbol. Reuse it in your tab content.
public struct MusicPlayerTabBarArtwork: View {
    let track: MusicPlayerTabBarTrack
    var cornerRadius: CGFloat

    public init(track: MusicPlayerTabBarTrack, cornerRadius: CGFloat = 12) {
        self.track = track
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                MeshGradient(width: 3, height: 3, points: MusicPlayerTabBarMath.meshPoints, colors: track.meshColors)
                LinearGradient(colors: [.white.opacity(0.18), .clear], startPoint: .topLeading, endPoint: .center)
                Image(systemName: track.systemImage)
                    .resizable()
                    .scaledToFit()
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.white.opacity(0.92))
                    .frame(width: side * 0.4, height: side * 0.4)
                    .shadow(color: .black.opacity(0.2), radius: side * 0.04, y: side * 0.02)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Helpers

struct MusicPlayerTabBarLayout {
    let mini: CGRect
    /// Where the mini player floats when the bar is not minimized.
    let restingMini: CGRect
    let slot: CGRect
    let container: CGRect
    let art: CGRect
    let artRadius: CGFloat
    let radius: CGFloat
    let tabBar: CGRect
    let progress: CGFloat
}

enum MusicPlayerTabBarMath {
    static let meshPoints: [SIMD2<Float>] = [
        [0, 0], [0.5, 0], [1, 0],
        [0, 0.5], [0.62, 0.42], [1, 0.5],
        [0, 1], [0.5, 1], [1, 1],
    ]

    static func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

    static func mix(_ a: CGRect, _ b: CGRect, _ t: CGFloat) -> CGRect {
        CGRect(x: mix(a.minX, b.minX, t), y: mix(a.minY, b.minY, t),
               width: mix(a.width, b.width, t), height: mix(a.height, b.height, t))
    }
}

/// Real Liquid Glass on iOS 26; a thin material with a hairline and soft shadow before that.
struct MusicPlayerTabBarGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    var interactive = false
    /// With an ID and namespace, the glass morphs with its neighbors inside a `GlassEffectContainer`.
    var id: String? = nil
    var namespace: Namespace.ID? = nil

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            if let id, let namespace {
                content
                    .glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
                    .glassEffectID(id, in: namespace)
            } else {
                content.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
            }
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom),
                        lineWidth: 0.75
                    )
                }
                .overlay { shape.strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5) }
                .shadow(color: .black.opacity(0.14), radius: 16, y: 6)
        }
    }
}

/// Groups the tab bar and mini player glass so they blend and morph together on iOS 26.
struct MusicPlayerTabBarGlassGroup<Content: View>: View {
    var spacing: CGFloat
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

// MARK: - Scroll tracking

/// What the tab content's scroll view reports to the shell.
public struct MusicPlayerTabBarScrollMetrics: Equatable {
    public let offset: CGFloat
    public let maxOffset: CGFloat
}

/// The shell's callback, handed down through the environment.
struct MusicPlayerTabBarScrollHandler {
    let report: (MusicPlayerTabBarScrollMetrics) -> Void
}

extension EnvironmentValues {
    @Entry var musicPlayerTabBarScrollHandler: MusicPlayerTabBarScrollHandler? = nil
}

struct MusicPlayerTabBarScrollTracker: ViewModifier {
    @Environment(\.musicPlayerTabBarScrollHandler) private var handler

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: MusicPlayerTabBarScrollMetrics.self) { geometry in
            MusicPlayerTabBarScrollMetrics(
                offset: geometry.contentOffset.y + geometry.contentInsets.top,
                maxOffset: max(geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom - geometry.containerSize.height, 0)
            )
        } action: { _, metrics in
            handler?.report(metrics)
        }
    }
}

public extension View {
    /// Attach to the `ScrollView` inside a `MusicPlayerTabBar` tab: scrolling down then
    /// minimizes the tab bar and docks the mini player inline; scrolling up restores them.
    func musicPlayerTabBarScrollTracking() -> some View {
        modifier(MusicPlayerTabBarScrollTracker())
    }
}

/// The full player's background: the artwork's mesh, darkened for legibility.
/// Crossfades when the track changes.
private struct MusicPlayerTabBarBackdrop: View {
    let track: MusicPlayerTabBarTrack

    var body: some View {
        ZStack {
            MeshGradient(width: 3, height: 3, points: MusicPlayerTabBarMath.meshPoints, colors: track.meshColors)
                .id(track.id)
                .transition(.opacity)
            LinearGradient(colors: [.black.opacity(0.15), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
        }
        .animation(.smooth(duration: 0.6), value: track.id)
    }
}

/// A capsule slider that thickens while dragged, used for the scrubber and the volume.
private struct MusicPlayerTabBarSlider: View {
    @Binding var value: Double
    let label: String
    let valueText: String
    var onEditingChanged: (Bool) -> Void = { _ in }

    @State private var isEditing = false
    private let spring = Animation.spring(response: 0.3, dampingFraction: 0.7)

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            ZStack(alignment: .leading) {
                Rectangle().fill(.white.opacity(0.22))
                Rectangle()
                    .fill(.white.opacity(isEditing ? 1 : 0.8))
                    .frame(width: min(max(value, 0), 1) * width)
            }
            .frame(height: isEditing ? 12 : 7)
            .clipShape(Capsule())
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        if !isEditing {
                            withAnimation(spring) { isEditing = true }
                            onEditingChanged(true)
                        }
                        value = min(max(drag.location.x / width, 0), 1)
                    }
                    .onEnded { _ in
                        withAnimation(spring) { isEditing = false }
                        onEditingChanged(false)
                    }
            )
        }
        .frame(height: 24)
        .scaleEffect(x: isEditing ? 1.03 : 1, y: 1)
        .sensoryFeedback(.selection, trigger: isEditing)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(valueText)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(value + 0.05, 1)
            case .decrement: value = max(value - 0.05, 0)
            @unknown default: break
            }
        }
    }
}

/// Pressing shows a soft circular highlight behind the symbol.
private struct MusicPlayerTabBarPressStyle: ButtonStyle {
    let highlight: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Circle().fill(highlight.opacity(configuration.isPressed ? 0.14 : 0)))
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Sample Data

public extension MusicPlayerTabBarTab {
    static let samples: [MusicPlayerTabBarTab] = [
        MusicPlayerTabBarTab(title: "Home", systemImage: "house.fill"),
        MusicPlayerTabBarTab(title: "New", systemImage: "square.grid.2x2.fill"),
        MusicPlayerTabBarTab(title: "Radio", systemImage: "dot.radiowaves.left.and.right"),
        MusicPlayerTabBarTab(title: "Library", systemImage: "square.stack.fill"),
    ]
}

public extension MusicPlayerTabBarTrack {
    static let samples: [MusicPlayerTabBarTrack] = [
        MusicPlayerTabBarTrack(
            title: "Neon Orchard", artist: "Velvet Coast", systemImage: "sun.horizon.fill",
            colors: [Color(red: 0.98, green: 0.42, blue: 0.32), Color(red: 0.93, green: 0.2, blue: 0.45), Color(red: 0.45, green: 0.14, blue: 0.5)],
            duration: 214
        ),
        MusicPlayerTabBarTrack(
            title: "Salt & Static", artist: "Juniper Hale", systemImage: "water.waves",
            colors: [Color(red: 0.1, green: 0.55, blue: 0.75), Color(red: 0.12, green: 0.25, blue: 0.55), Color(red: 0.3, green: 0.8, blue: 0.75)],
            duration: 187
        ),
        MusicPlayerTabBarTrack(
            title: "Afterglow District", artist: "Mira Sol", systemImage: "moon.stars.fill",
            colors: [Color(red: 0.2, green: 0.16, blue: 0.45), Color(red: 0.55, green: 0.3, blue: 0.85), Color(red: 0.95, green: 0.55, blue: 0.5)],
            duration: 241
        ),
        MusicPlayerTabBarTrack(
            title: "Northbound", artist: "Kites Over Lisbon", systemImage: "leaf.fill",
            colors: [Color(red: 0.2, green: 0.5, blue: 0.3), Color(red: 0.8, green: 0.75, blue: 0.35), Color(red: 0.1, green: 0.3, blue: 0.25)],
            duration: 198
        ),
    ]
}

// MARK: - Preview

#Preview("Music Player with Tab Bar") {
    MusicPlayerTabBar { tab in
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(MusicPlayerTabBarTab.samples[tab].title)
                    .font(.largeTitle.bold())
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                    ForEach(Array((MusicPlayerTabBarTrack.samples + MusicPlayerTabBarTrack.samples.reversed()).enumerated()), id: \.offset) { _, track in
                        VStack(alignment: .leading, spacing: 6) {
                            MusicPlayerTabBarArtwork(track: track, cornerRadius: 10)
                                .aspectRatio(1, contentMode: .fit)
                            Text(track.title).font(.subheadline.weight(.medium)).lineLimit(1)
                            Text(track.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            }
            .padding(20)
        }
        .musicPlayerTabBarScrollTracking()
    }
}
