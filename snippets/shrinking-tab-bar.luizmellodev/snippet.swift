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

/// A scrolling screen with a floating Liquid Glass tab bar that gets out of the way.
///
/// The bar is a glass capsule inset from the screen edges, with a separate glass
/// circle for search beside it. Scroll down and it minimizes the way iOS 26 does:
/// the capsule collapses into a small circle holding only the selected tab, labels
/// gone, while the search circle shrinks to match. Scroll up (or reach the top) and
/// it springs back out. On iOS 26 both shapes share a `GlassEffectContainer`, so the
/// glass melts and re-forms as they morph; earlier systems get a material capsule.
///
/// Direction is read with `onScrollGeometryChange` and a small hysteresis threshold
/// measured from the last turning point, so tiny jitters and the rubber-band bounce
/// at either end never make it flicker. Tapping the selected tab again scrolls to
/// the top; tapping the minimized circle expands the bar.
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
    @State private var isCompact = false
    /// The offset where the current scroll direction started.
    @State private var anchor: CGFloat = 0
    @State private var bottomInset: CGFloat = 0
    @State private var bounces: [Int: Int] = [:]
    @Namespace private var namespace

    private let barHeight: CGFloat = 62
    private let compactSide: CGFloat = 50
    private let spring = Animation.spring(response: 0.46, dampingFraction: 0.8)

    /// - Parameters:
    ///   - threshold: Points of travel in one direction before the bar changes state.
    ///   - scrollPosition: Optional handle to drive or observe the scroll view.
    ///   - accessorySystemImage: Symbol for the separate glass circle (search by default). Pass `nil` to hide it.
    ///   - content: The scrolling content for the selected tab index.
    public init(
        tabs: [ShrinkingTabBarTab] = ShrinkingTabBarTab.samples,
        tint: Color = Color(red: 0.0, green: 0.48, blue: 1.0),
        threshold: CGFloat = 28,
        selection: Binding<Int>? = nil,
        scrollPosition: Binding<ScrollPosition>? = nil,
        accessorySystemImage: String? = "magnifyingglass",
        accessoryLabel: String = "Search",
        onAccessory: @escaping () -> Void = {},
        @ViewBuilder content: @escaping (Int) -> Content
    ) {
        precondition(!tabs.isEmpty, "ShrinkingTabBar needs at least one tab.")
        self.tabs = tabs
        self.tint = tint
        self.threshold = threshold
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
        .contentMargins(.bottom, barHeight + 18, for: .scrollContent)
        .onScrollGeometryChange(for: ShrinkingTabBarMetrics.self) { geometry in
            ShrinkingTabBarMetrics(
                offset: geometry.contentOffset.y + geometry.contentInsets.top,
                maxOffset: max(geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom - geometry.containerSize.height, 0)
            )
        } action: { _, metrics in
            handle(metrics)
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomInset = $0 }
        .overlay(alignment: .bottom) { bar }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: isCompact)
        .sensoryFeedback(.selection, trigger: selection)
    }

    // MARK: Direction

    private func handle(_ metrics: ShrinkingTabBarMetrics) {
        // Clamp away rubber-banding so the bounce at either end isn't read as a direction change.
        let y = min(max(metrics.offset, 0), metrics.maxOffset)
        if metrics.offset <= 6 {
            setCompact(false)
            anchor = y
            return
        }
        if isCompact {
            anchor = max(anchor, y)            // deepest point while compact
            if anchor - y > threshold {
                setCompact(false)
                anchor = y
            }
        } else {
            anchor = min(anchor, y)            // shallowest point while expanded
            if y - anchor > threshold {
                setCompact(true)
                anchor = y
            }
        }
    }

    private func setCompact(_ value: Bool) {
        guard value != isCompact else { return }
        withAnimation(spring) { isCompact = value }
    }

    // MARK: Bar

    private var bar: some View {
        let compact = isCompact
        return ShrinkingTabBarGlassGroup(spacing: 14) {
            HStack(alignment: .bottom, spacing: 10) {
                tabCapsule(compact: compact)
                if let accessorySystemImage {
                    Spacer(minLength: 0)
                    accessoryButton(accessorySystemImage, compact: compact)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, compact ? 22 : 16)
        .padding(.bottom, barBottom)
        .ignoresSafeArea(edges: .bottom)
    }

    /// The tabs in one glass capsule. Minimized, only the selected tab survives,
    /// and the capsule pulls in around it until it is a circle.
    private func tabCapsule(compact: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                if !compact || index == selection {
                    tabButton(tab, index: index, compact: compact)
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.5)), removal: .opacity.combined(with: .scale(scale: 0.4))))
                }
            }
        }
        .padding(compact ? 0 : 4)
        .frame(maxWidth: compact ? compactSide : .infinity)
        .frame(height: compact ? compactSide : barHeight)
        .modifier(ShrinkingTabBarGlass(shape: Capsule(), id: "tabs", namespace: namespace))
    }

    private func tabButton(_ tab: ShrinkingTabBarTab, index: Int, compact: Bool) -> some View {
        let selected = selection == index
        return Button { select(index, compact: compact) } label: {
            VStack(spacing: 2) {
                Image(systemName: tab.systemImage)
                    .symbolVariant(selected ? .fill : .none)
                    .font(.system(size: compact ? 19 : 20, weight: .medium))
                    .symbolEffect(.bounce.down, value: bounces[index, default: 0])
                    .frame(height: 26)
                    .overlay(alignment: .topTrailing) { badge(tab.badge, compact: compact) }
                if !compact {
                    Text(tab.title)
                        .font(.system(size: 10, weight: .semibold))
                        .lineLimit(1)
                        .transition(.opacity.combined(with: .scale(scale: 0.5, anchor: .top)))
                }
            }
            .foregroundStyle(selected ? tint : Color.primary)
            .frame(maxWidth: compact ? compactSide : .infinity)
            .frame(height: compact ? compactSide : barHeight - 8)
            .background {
                // The selection pill slides between tabs; minimized, the circle itself is the selection.
                if selected && !compact {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                        .matchedGeometryEffect(id: "selection", in: namespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.badge.map { "\(tab.title), \($0) new" } ?? tab.title)
        .accessibilityHint(compact ? "Shows all tabs" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private func badge(_ value: Int?, compact: Bool) -> some View {
        if let value, value > 0, !compact {
            Text(value > 99 ? "99+" : "\(value)")
                .font(.system(size: 10, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 4.5)
                .frame(minWidth: 17, minHeight: 17)
                .background(Capsule().fill(Color.red))
                .offset(x: 11, y: -5)
                .transition(.scale.combined(with: .opacity))
        }
    }

    private func accessoryButton(_ symbol: String, compact: Bool) -> some View {
        let side = compact ? compactSide : barHeight
        return Button(action: onAccessory) {
            Image(systemName: symbol)
                .font(.system(size: compact ? 18 : 20, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: side, height: side)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .modifier(ShrinkingTabBarGlass(shape: Circle(), id: "accessory", namespace: namespace))
        .accessibilityLabel(accessoryLabel)
    }

    private func select(_ index: Int, compact: Bool) {
        bounces[index, default: 0] += 1
        if compact {
            // The minimized circle opens the bar back up instead of switching.
            setCompact(false)
            return
        }
        if index == selection {
            // Re-tapping the current tab scrolls to the top, like system tab bars.
            withAnimation(.smooth(duration: 0.5)) { position.wrappedValue.scrollTo(edge: .top) }
            return
        }
        withAnimation(spring) {
            if let selectionBinding { selectionBinding.wrappedValue = index } else { localSelection = index }
        }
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
