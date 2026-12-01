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

/// A scrolling screen with a custom bottom tab bar that gets out of the way.
///
/// Scroll down and the full-width bar condenses into a floating glass capsule:
/// shorter, labels gone, smaller icons. Scroll up (or reach the top) and it
/// springs back. Direction is read with `onScrollGeometryChange` and a small
/// hysteresis threshold measured from the last turning point, so tiny jitters
/// and the rubber-band bounce at either end never make it flicker.
/// Tapping the selected tab again scrolls back to the top.
public struct ShrinkingTabBar<Content: View>: View {
    let tabs: [ShrinkingTabBarTab]
    var tint: Color
    var threshold: CGFloat
    var selectionBinding: Binding<Int>?
    var scrollPosition: Binding<ScrollPosition>?
    let content: (Int) -> Content

    @State private var localSelection = 0
    @State private var localPosition = ScrollPosition(edge: .top)
    @State private var isCompact = false
    /// The offset where the current scroll direction started.
    @State private var anchor: CGFloat = 0
    @State private var bottomInset: CGFloat = 0
    @State private var bounces: [Int: Int] = [:]
    @Namespace private var namespace

    private let fullHeight: CGFloat = 54
    private let spring = Animation.spring(response: 0.42, dampingFraction: 0.78)

    /// - Parameters:
    ///   - threshold: Points of travel in one direction before the bar changes state.
    ///   - scrollPosition: Optional handle to drive or observe the scroll view.
    ///   - content: The scrolling content for the selected tab index.
    public init(
        tabs: [ShrinkingTabBarTab] = ShrinkingTabBarTab.samples,
        tint: Color = Color(red: 0.0, green: 0.48, blue: 1.0),
        threshold: CGFloat = 28,
        selection: Binding<Int>? = nil,
        scrollPosition: Binding<ScrollPosition>? = nil,
        @ViewBuilder content: @escaping (Int) -> Content
    ) {
        precondition(!tabs.isEmpty, "ShrinkingTabBar needs at least one tab.")
        self.tabs = tabs
        self.tint = tint
        self.threshold = threshold
        self.selectionBinding = selection
        self.scrollPosition = scrollPosition
        self.content = content
    }

    private var selection: Int { selectionBinding?.wrappedValue ?? localSelection }
    private var position: Binding<ScrollPosition> { scrollPosition ?? $localPosition }

    public var body: some View {
        ScrollView {
            content(selection)
        }
        .scrollPosition(position)
        .contentMargins(.bottom, fullHeight + 12, for: .scrollContent)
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
        return HStack(spacing: compact ? 2 : 0) {
            ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                tabButton(tab, index: index, compact: compact)
            }
        }
        .padding(.horizontal, compact ? 6 : 10)
        .padding(.top, compact ? 5 : 6)
        .padding(.bottom, compact ? 5 : max(bottomInset, 8))
        .frame(maxWidth: compact ? 240 : .infinity)
        .background {
            RoundedRectangle(cornerRadius: compact ? 27 : 0, style: .continuous)
                .fill(.regularMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: compact ? 27 : 0, style: .continuous)
                        .strokeBorder(Color.primary.opacity(compact ? 0.08 : 0), lineWidth: 0.5)
                }
                .overlay(alignment: .top) {
                    Divider().opacity(compact ? 0 : 1)
                }
                .shadow(color: .black.opacity(compact ? 0.16 : 0), radius: 18, y: 8)
        }
        .padding(.bottom, compact ? max(bottomInset - 4, 12) : 0)
        .ignoresSafeArea(edges: .bottom)
    }

    private func tabButton(_ tab: ShrinkingTabBarTab, index: Int, compact: Bool) -> some View {
        let selected = selection == index
        return Button { select(index) } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.systemImage)
                    .symbolVariant(selected ? .fill : .none)
                    .font(.system(size: compact ? 17 : 21, weight: .semibold))
                    .symbolEffect(.bounce.down, value: bounces[index, default: 0])
                    .frame(height: compact ? 22 : 26)
                    .overlay(alignment: .topTrailing) {
                        if let badge = tab.badge, badge > 0 {
                            Text(badge > 99 ? "99+" : "\(badge)")
                                .font(.system(size: compact ? 9 : 10, weight: .bold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 4.5)
                                .frame(minWidth: compact ? 15 : 17, minHeight: compact ? 15 : 17)
                                .background(Capsule().fill(Color.red))
                                .offset(x: compact ? 9 : 11, y: compact ? -5 : -6)
                        }
                    }
                if !compact {
                    Text(tab.title)
                        .font(.system(size: 10, weight: .semibold))
                        .transition(.opacity.combined(with: .scale(scale: 0.6, anchor: .top)))
                }
            }
            .foregroundStyle(selected ? tint : Color.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: compact ? 44 : fullHeight - 6)
            .background {
                if selected {
                    Capsule()
                        .fill(tint.opacity(0.13))
                        .padding(.horizontal, compact ? 0 : 10)
                        .matchedGeometryEffect(id: "selection", in: namespace)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.badge.map { "\(tab.title), \($0) new" } ?? tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
            isCompact = false
        }
        position.wrappedValue.scrollTo(edge: .top)
    }
}

struct ShrinkingTabBarMetrics: Equatable {
    let offset: CGFloat
    let maxOffset: CGFloat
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
            .frame(height: 190)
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
