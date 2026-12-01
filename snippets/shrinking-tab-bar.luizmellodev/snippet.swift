import SwiftUI

// MARK: - Model

public struct ShrinkingTabBarTab: Identifiable, Hashable {
    public let id: String
    public let title: String
    /// Outline symbol name; the selected tab uses its `.fill` variant automatically.
    public let systemImage: String
    public let badge: Int?

    public init(title: String, systemImage: String, badge: Int? = nil) {
        self.id = title
        self.title = title
        self.systemImage = systemImage
        self.badge = badge
    }
}

// MARK: - Container

/// A scrolling screen with a floating Liquid Glass tab bar that shrinks as you read.
///
/// Instagram-style: the bar never collapses into a single button. All tabs stay,
/// but while you scroll down the capsule gets smaller in proportion to the distance
/// scrolled: it loses height (62 to 44pt), the labels fade and fold away leaving
/// slightly smaller icons, and the capsule narrows and sinks toward the bottom edge.
/// Scroll up, even a little, and it grows back by the same proportion; reaching the
/// top restores it fully. When the scroll comes to rest the bar finishes the move
/// with a short spring, so it never stays half-shrunk.
///
/// Everything is driven by one `progress` value (0 = full, 1 = small) updated from
/// `onScrollGeometryChange`, with the rubber-band bounce at either end clamped away.
/// On iOS 26 the capsule is real interactive Liquid Glass; earlier systems get a
/// material capsule. Every tab stays tappable in the small state, the selection pill
/// slides between tabs, and tapping the selected tab again scrolls to the top.
public struct ShrinkingTabBar<Content: View>: View {
    let tabs: [ShrinkingTabBarTab]
    var tint: Color
    var threshold: CGFloat
    var selectionBinding: Binding<Int>?
    var scrollPosition: Binding<ScrollPosition>?
    var accessorySystemImage: String?
    var accessoryLabel: String
    var onAccessory: () -> Void
    let content: (Int) -> Content

    @State private var localSelection = 0
    @State private var localPosition = ScrollPosition(edge: .top)
    /// 0 = full size, 1 = fully shrunk. Follows the scroll distance.
    @State private var progress: CGFloat = 0
    /// Last clamped offset, to measure each scroll step.
    @State private var lastOffset: CGFloat = 0
    /// Flips only at the ends of the range; drives the haptic.
    @State private var isCompact = false
    @State private var bottomInset: CGFloat = 0
    @State private var bounces: [Int: Int] = [:]
    @Namespace private var namespace

    private let fullHeight: CGFloat = 62
    private let smallHeight: CGFloat = 44
    private let spring = Animation.spring(response: 0.46, dampingFraction: 0.8)
    private let settleSpring = Animation.spring(response: 0.32, dampingFraction: 0.86)

    /// - Parameters:
    ///   - threshold: Points of scrolling that take the bar from full size to fully shrunk (and back).
    ///   - scrollPosition: Optional handle to drive or observe the scroll view.
    ///   - accessorySystemImage: Optional symbol for a separate glass circle beside the bar that shrinks with it. `nil` (default) hides it.
    ///   - content: The scrolling content for the selected tab index.
    public init(
        tabs: [ShrinkingTabBarTab] = ShrinkingTabBarTab.samples,
        tint: Color = Color(red: 0.0, green: 0.48, blue: 1.0),
        threshold: CGFloat = 90,
        selection: Binding<Int>? = nil,
        scrollPosition: Binding<ScrollPosition>? = nil,
        accessorySystemImage: String? = nil,
        accessoryLabel: String = "Search",
        onAccessory: @escaping () -> Void = {},
        @ViewBuilder content: @escaping (Int) -> Content
    ) {
        precondition(!tabs.isEmpty, "ShrinkingTabBar needs at least one tab.")
        self.tabs = tabs
        self.tint = tint
        self.threshold = max(threshold, 1)
        self.selectionBinding = selection
        self.scrollPosition = scrollPosition
        self.accessorySystemImage = accessorySystemImage
        self.accessoryLabel = accessoryLabel
        self.onAccessory = onAccessory
        self.content = content
    }

    private var selection: Int { selectionBinding?.wrappedValue ?? localSelection }
    private var position: Binding<ScrollPosition> { scrollPosition ?? $localPosition }
    private var barBottom: CGFloat { max(bottomInset - 12, 14) }

    public var body: some View {
        ScrollView {
            content(selection)
        }
        .scrollPosition(position)
        // Content keeps scrolling under the glass; only the end of the list stops above it.
        .contentMargins(.bottom, fullHeight + 18, for: .scrollContent)
        .onScrollGeometryChange(for: ShrinkingTabBarMetrics.self) { geometry in
            ShrinkingTabBarMetrics(
                offset: geometry.contentOffset.y + geometry.contentInsets.top,
                maxOffset: max(geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom - geometry.containerSize.height, 0)
            )
        } action: { _, metrics in
            track(metrics)
        }
        .onScrollPhaseChange { _, phase in
            if phase == .idle { settle() }
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomInset = $0 }
        .overlay(alignment: .bottom) { bar }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: isCompact)
        .sensoryFeedback(.selection, trigger: selection)
    }

    // MARK: Scroll tracking

    private func track(_ metrics: ShrinkingTabBarMetrics) {
        // Clamp away rubber-banding so the bounce at either end doesn't move the bar.
        let y = min(max(metrics.offset, 0), metrics.maxOffset)
        let delta = y - lastOffset
        defer { lastOffset = y }
        guard delta != 0 else { return }

        var next = progress + delta / threshold
        if delta < 0 {
            // Scrolling up: shrink back proportionally, but fast enough to be exactly
            // full-size when the top is reached, even if the last stretch is short.
            next = lastOffset > 0 ? min(next, progress * y / lastOffset) : 0
        }
        next = min(max(next, 0), 1)
        if y <= 0.5 { next = 0 }
        setProgress(next, animated: abs(next - progress) > 0.3)
    }

    /// When the scroll comes to rest, finish the move to whichever end is nearer.
    private func settle() {
        let target: CGFloat = (progress > 0.5 && lastOffset > 0.5) ? 1 : 0
        setProgress(target, animated: true)
    }

    private func setProgress(_ value: CGFloat, animated: Bool) {
        guard value != progress else { return }
        // Big jumps (a programmatic scroll that reports once) get a spring instead of a snap.
        if animated {
            withAnimation(settleSpring) { progress = value }
        } else {
            progress = value
        }
        if value >= 1 { isCompact = true } else if value <= 0 { isCompact = false }
    }

    // MARK: Bar

    private func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * progress }

    private var bar: some View {
        let height = mix(fullHeight, smallHeight)
        return ShrinkingTabBarGlassGroup(spacing: 12) {
            HStack(alignment: .bottom, spacing: mix(10, 8)) {
                tabCapsule(height: height)
                if let accessorySystemImage {
                    accessoryButton(accessorySystemImage, side: height)
                }
            }
        }
        // Narrows from the sides and sinks toward the home indicator as it shrinks.
        .padding(.horizontal, mix(16, 54))
        .padding(.bottom, max(barBottom - mix(0, 10), 6))
        .ignoresSafeArea(edges: .bottom)
    }

    /// All the tabs in one glass capsule, at every size.
    private func tabCapsule(height: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                tabButton(tab, index: index, height: height - 8)
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .modifier(ShrinkingTabBarGlass(shape: Capsule(), id: "tabs", namespace: namespace))
    }

    private func tabButton(_ tab: ShrinkingTabBarTab, index: Int, height: CGFloat) -> some View {
        let selected = selection == index
        let labelVisibility = max(0, 1 - progress * 1.8)
        return Button { select(index) } label: {
            VStack(spacing: mix(2, 0)) {
                Image(systemName: tab.systemImage)
                    .symbolVariant(selected ? .fill : .none)
                    .font(.system(size: mix(20, 17), weight: .medium))
                    .symbolEffect(.bounce.down, value: bounces[index, default: 0])
                    .frame(height: mix(26, 24))
                    .overlay(alignment: .topTrailing) { badge(tab.badge) }
                // The label folds away: fades, scales toward the icon and gives up its height.
                Text(tab.title)
                    .font(.system(size: 10, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize()
                    .scaleEffect(mix(1, 0.6), anchor: .top)
                    .opacity(labelVisibility)
                    .frame(height: mix(12, 0), alignment: .top)
                    .clipped()
                    .accessibilityHidden(true)
            }
            .foregroundStyle(selected ? tint : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                // The selection pill slides between tabs and shrinks with the bar.
                if selected {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                        .matchedGeometryEffect(id: "selection", in: namespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.badge.map { "\(tab.title), \($0) new" } ?? tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private func badge(_ value: Int?) -> some View {
        if let value, value > 0 {
            Text(value > 99 ? "99+" : "\(value)")
                .font(.system(size: 10, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 4.5)
                .frame(minWidth: 17, minHeight: 17)
                .background(Capsule().fill(Color.red))
                .scaleEffect(mix(1, 0.82))
                .offset(x: mix(11, 9), y: mix(-5, -4))
        }
    }

    private func accessoryButton(_ symbol: String, side: CGFloat) -> some View {
        Button(action: onAccessory) {
            Image(systemName: symbol)
                .font(.system(size: mix(20, 17), weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: side, height: side)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .modifier(ShrinkingTabBarGlass(shape: Circle(), id: "accessory", namespace: namespace))
        .accessibilityLabel(accessoryLabel)
    }

    private func select(_ index: Int) {
        bounces[index, default: 0] += 1
        if index == selection {
            // Re-tapping the current tab scrolls to the top, like system tab bars.
            withAnimation(.smooth(duration: 0.5)) { position.wrappedValue.scrollTo(edge: .top) }
            return
        }
        withAnimation(spring) {
            if let selectionBinding { selectionBinding.wrappedValue = index } else { localSelection = index }
            progress = 0
        }
        isCompact = false
        position.wrappedValue.scrollTo(edge: .top)
    }
}

struct ShrinkingTabBarMetrics: Equatable {
    let offset: CGFloat
    let maxOffset: CGFloat
}

// MARK: - Glass

/// Real Liquid Glass on iOS 26 (interactive, with a morph ID); a thin material,
/// hairline and soft shadow before that.
struct ShrinkingTabBarGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    let id: String
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .glassEffect(.regular.interactive(), in: shape)
                .glassEffectID(id, in: namespace)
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

/// Groups glass shapes so they blend and morph together on iOS 26.
struct ShrinkingTabBarGlassGroup<Content: View>: View {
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

// MARK: - Sample feed

/// A post for the sample feed shown in the preview and demo.
public struct ShrinkingTabBarPost: Identifiable, Hashable {
    public let id: Int
    public let author: String
    public let handle: String
    public let time: String
    public let text: String
    public let systemImage: String
    public let colors: [Color]
    public let likes: Int
    public let replies: Int

    var initials: String {
        author.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }
}

/// A simple social card, so the preview has something real to scroll.
public struct ShrinkingTabBarPostCard: View {
    let post: ShrinkingTabBarPost

    public init(post: ShrinkingTabBarPost) { self.post = post }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text(post.initials)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(LinearGradient(colors: post.colors, startPoint: .topLeading, endPoint: .bottomTrailing)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(post.author).font(.subheadline.weight(.semibold))
                    Text("\(post.handle) · \(post.time)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "ellipsis").foregroundStyle(.secondary)
            }

            Text(post.text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)

            ZStack {
                LinearGradient(colors: post.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: post.systemImage)
                    .font(.system(size: 56, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.white.opacity(0.9))
            }
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityHidden(true)

            HStack(spacing: 22) {
                Label("\(post.likes)", systemImage: "heart")
                Label("\(post.replies)", systemImage: "bubble.right")
                Label("Share", systemImage: "square.and.arrow.up").labelStyle(.iconOnly)
                Spacer()
                Image(systemName: "bookmark")
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Sample Data

public extension ShrinkingTabBarTab {
    static let samples: [ShrinkingTabBarTab] = [
        ShrinkingTabBarTab(title: "Home", systemImage: "house"),
        ShrinkingTabBarTab(title: "Explore", systemImage: "safari"),
        ShrinkingTabBarTab(title: "Inbox", systemImage: "tray", badge: 3),
        ShrinkingTabBarTab(title: "Profile", systemImage: "person.crop.circle"),
    ]
}

public extension ShrinkingTabBarPost {
    static let samples: [ShrinkingTabBarPost] = [
        ShrinkingTabBarPost(id: 0, author: "Ana Ribeiro", handle: "@anaribeiro", time: "2m",
                            text: "Finally finished the trail loop above the lake. 14 km, 600 m of climbing and a very happy dog.",
                            systemImage: "mountain.2.fill", colors: [Color(red: 0.2, green: 0.6, blue: 0.5), Color(red: 0.1, green: 0.35, blue: 0.5)], likes: 128, replies: 14),
        ShrinkingTabBarPost(id: 1, author: "Theo Park", handle: "@theopark", time: "18m",
                            text: "Sourdough attempt #9. The crumb is finally open enough to be proud of.",
                            systemImage: "birthday.cake.fill", colors: [Color(red: 0.95, green: 0.6, blue: 0.3), Color(red: 0.8, green: 0.35, blue: 0.3)], likes: 342, replies: 41),
        ShrinkingTabBarPost(id: 2, author: "Maya Lindqvist", handle: "@mayal", time: "1h",
                            text: "Night shoot from the rooftop. Long exposures on a tripod and a lot of patience.",
                            systemImage: "moon.stars.fill", colors: [Color(red: 0.25, green: 0.2, blue: 0.55), Color(red: 0.1, green: 0.1, blue: 0.3)], likes: 89, replies: 6),
        ShrinkingTabBarPost(id: 3, author: "Jonas Weber", handle: "@jweber", time: "3h",
                            text: "Shipped the new onboarding today. Signup completion is up 18% in the first few hours.",
                            systemImage: "chart.line.uptrend.xyaxis", colors: [Color(red: 0.2, green: 0.5, blue: 0.95), Color(red: 0.35, green: 0.3, blue: 0.85)], likes: 512, replies: 73),
        ShrinkingTabBarPost(id: 4, author: "Lena Costa", handle: "@lenacosta", time: "5h",
                            text: "Farmers market haul: heirloom tomatoes, peaches and way too much basil.",
                            systemImage: "basket.fill", colors: [Color(red: 0.9, green: 0.35, blue: 0.35), Color(red: 0.95, green: 0.65, blue: 0.3)], likes: 201, replies: 22),
        ShrinkingTabBarPost(id: 5, author: "Sam Okafor", handle: "@samokafor", time: "8h",
                            text: "New studio setup is done. Same desk, better light, far fewer cables.",
                            systemImage: "desktopcomputer", colors: [Color(red: 0.4, green: 0.45, blue: 0.5), Color(red: 0.2, green: 0.25, blue: 0.3)], likes: 77, replies: 9),
    ]
}

// MARK: - Preview

#Preview("Shrinking Tab Bar") {
    ShrinkingTabBar { _ in
        LazyVStack(spacing: 14) {
            ForEach(ShrinkingTabBarPost.samples + ShrinkingTabBarPost.samples.map {
                ShrinkingTabBarPost(id: $0.id + 100, author: $0.author, handle: $0.handle, time: $0.time, text: $0.text,
                                    systemImage: $0.systemImage, colors: $0.colors, likes: $0.likes, replies: $0.replies)
            }) { post in
                ShrinkingTabBarPostCard(post: post)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
    .background(Color(.systemGroupedBackground))
}
