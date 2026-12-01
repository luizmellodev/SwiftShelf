import SwiftUI

// MARK: - Model

public struct StretchyProfileHeaderStat: Identifiable {
    public var id: String { label }
    let value: String
    let label: String

    public init(value: String, label: String) {
        self.value = value
        self.label = label
    }
}

/// Everything the profile screen shows. The cover is a gradient scene and the
/// avatar a gradient monogram, so the snippet needs no image assets.
public struct StretchyProfileHeaderProfile {
    let name: String
    let handle: String
    let bio: String
    let location: String
    let link: String
    let joined: String
    let postCount: String
    let stats: [StretchyProfileHeaderStat]
    /// Top-to-bottom sky colors for the cover.
    let coverColors: [Color]
    let avatarColors: [Color]

    public init(
        name: String, handle: String, bio: String, location: String, link: String, joined: String,
        postCount: String, stats: [StretchyProfileHeaderStat], coverColors: [Color], avatarColors: [Color]
    ) {
        self.name = name
        self.handle = handle
        self.bio = bio
        self.location = location
        self.link = link
        self.joined = joined
        self.postCount = postCount
        self.stats = stats
        self.coverColors = coverColors
        self.avatarColors = avatarColors
    }

    var initials: String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }

    public static let samples: [StretchyProfileHeaderProfile] = [
        StretchyProfileHeaderProfile(
            name: "Maya Okafor",
            handle: "@mayaokafor",
            bio: "Product designer at a small studio. Type nerd, film photographer, slow runner. Building tools that feel calm.",
            location: "Lisbon",
            link: "maya.design",
            joined: "Joined March 2019",
            postCount: "1,284 posts",
            stats: [
                .init(value: "1,284", label: "Posts"),
                .init(value: "18.2K", label: "Followers"),
                .init(value: "612", label: "Following"),
            ],
            coverColors: [Color(red: 0.98, green: 0.62, blue: 0.42), Color(red: 0.86, green: 0.36, blue: 0.45), Color(red: 0.32, green: 0.22, blue: 0.45)],
            avatarColors: [Color(red: 1.0, green: 0.62, blue: 0.4), Color(red: 0.88, green: 0.3, blue: 0.42)]
        )
    ]
}

public struct StretchyProfileHeaderPost: Identifiable {
    public let id = UUID()
    let text: String
    let time: String
    let replies: Int
    let likes: Int

    public init(text: String, time: String, replies: Int, likes: Int) {
        self.text = text
        self.time = time
        self.replies = replies
        self.likes = likes
    }

    public static let samples: [StretchyProfileHeaderPost] = [
        .init(text: "Shipped the new onboarding today. Cut it from 7 screens to 3 and completion went up 22%. Less really is more.", time: "2h", replies: 24, likes: 318),
        .init(text: "Hot take: every settings screen should have a search field once it passes 20 rows.", time: "5h", replies: 61, likes: 902),
        .init(text: "Developed a roll of Portra 400 from the coast trip. The light in Sintra at 7pm is unreal.", time: "1d", replies: 12, likes: 244),
        .init(text: "Spring animations with a damping of 0.8 are the sweet spot for almost everything. Change my mind.", time: "2d", replies: 88, likes: 1_203),
        .init(text: "Reading list this month: The Shape of Design, Thinking with Type, and a very old Dieter Rams interview.", time: "3d", replies: 9, likes: 156),
        .init(text: "New personal best on the 10K this morning. 48:12. Slow runner, but a consistent one.", time: "4d", replies: 31, likes: 410),
        .init(text: "If your empty state has no next action, it isn't an empty state. It's a dead end.", time: "6d", replies: 40, likes: 733),
        .init(text: "Studio is hiring a junior designer in Lisbon. DMs open, portfolios over résumés.", time: "1w", replies: 57, likes: 512),
    ]
}

// MARK: - Screen

/// A full profile screen. Pull down and the cover stretches and blurs; scroll
/// up and it collapses into a compact top bar, while the large avatar shrinks
/// and travels into that bar next to the name — every frame driven directly by
/// the scroll offset (`onScrollGeometryChange`), so it tracks your finger.
/// The section tabs scroll with the page until they meet the compact bar,
/// then stay pinned right below it.
public struct StretchyProfileHeader<Content: View>: View {
    let profile: StretchyProfileHeaderProfile
    let tabs: [String]
    var coverHeight: CGFloat
    var onBack: (() -> Void)?
    var onFollow: (Bool) -> Void
    let content: (String) -> Content

    @State private var offset: CGFloat = 0
    @State private var isCollapsed = false
    @State private var selectedTab: String
    @State private var isFollowing = false
    /// Height of the bio block above the tabs, measured so we know when the
    /// tabs reach the compact bar.
    @State private var infoHeight: CGFloat = 0
    @Namespace private var tabUnderline
    @Namespace private var pinnedTabUnderline

    private let avatarLarge: CGFloat = 88
    private let avatarSmall: CGFloat = 32
    private let barHeight: CGFloat = 52

    public init(
        profile: StretchyProfileHeaderProfile,
        tabs: [String] = ["Posts", "Replies", "Media", "Likes"],
        coverHeight: CGFloat = 150,
        onBack: (() -> Void)? = nil,
        onFollow: @escaping (Bool) -> Void = { _ in },
        @ViewBuilder content: @escaping (String) -> Content
    ) {
        self.profile = profile
        self.tabs = tabs
        self.coverHeight = coverHeight
        self.onBack = onBack
        self.onFollow = onFollow
        self.content = content
        self._selectedTab = State(initialValue: tabs.first ?? "")
    }

    public var body: some View {
        GeometryReader { geo in
            let topInset = geo.safeAreaInsets.top
            let cover = coverHeight + topInset
            // Scroll distance over which the cover collapses into the bar.
            let travel = coverHeight - barHeight
            // The tabs pin once their top edge reaches the bottom of the compact bar.
            let barBottom = topInset + barHeight
            let tabsPinned = infoHeight > 0 && cover + infoHeight - offset <= barBottom

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: cover)
                    info
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { infoHeight = $0 }
                    // Stays in the layout to keep the content in place; hidden
                    // while its pinned twin is showing.
                    tabBar(namespace: tabUnderline)
                        .opacity(tabsPinned ? 0 : 1)
                        .allowsHitTesting(!tabsPinned)
                    content(selectedTab)
                }
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, new in
                offset = new
                let collapsed = new >= travel
                if collapsed != isCollapsed { isCollapsed = collapsed }
            }
            .overlay(alignment: .top) {
                header(topInset: topInset, cover: cover, travel: travel, tabsPinned: tabsPinned)
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(Color(.systemBackground))
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: isCollapsed)
    }

    // MARK: Header

    private func header(topInset: CGFloat, cover: CGFloat, travel: CGFloat, tabsPinned: Bool) -> some View {
        let pull = max(-offset, 0)
        let progress = min(max(offset / travel, 0), 1)
        let eased = progress * progress * (3 - 2 * progress)
        let height = max(cover - offset, topInset + barHeight)

        // Avatar: from overlapping the cover's bottom edge to the compact bar.
        let barAvatarX = (onBack == nil ? 16 : 16 + 36 + 12) + avatarSmall / 2
        let start = CGPoint(x: 20 + avatarLarge / 2, y: cover)
        let end = CGPoint(x: barAvatarX, y: topInset + barHeight / 2)
        let avatarSize = avatarLarge + (avatarSmall - avatarLarge) * eased
        let center = CGPoint(
            x: start.x + (end.x - start.x) * eased,
            y: start.y + (end.y - start.y) * progress + pull
        )
        // The compact title rises in during the last stretch of the collapse.
        let titleReveal = min(max((progress - 0.7) / 0.3, 0), 1)
        // The solid compact bar fades in over the last part of the collapse
        // and is fully opaque once collapsed, so no cover art shows through.
        let barFill = min(max((progress - 0.55) / 0.45, 0), 1)

        return ZStack(alignment: .topLeading) {
            coverArt(pull: pull, progress: progress)
                .frame(height: height)
                .frame(maxWidth: .infinity)
                .clipped()
                .allowsHitTesting(false)

            compactBarBackground
                .frame(height: topInset + barHeight)
                .frame(maxWidth: .infinity)
                .opacity(barFill)
                .allowsHitTesting(false)

            if tabsPinned {
                tabBar(namespace: pinnedTabUnderline)
                    .background(Color(.systemBackground))
                    .offset(y: topInset + barHeight)
            }

            topBar(topInset: topInset, titleReveal: titleReveal, avatarSpace: barAvatarX + avatarSmall / 2)

            avatar(size: avatarSize, collapse: eased)
                .scaleEffect(1 + min(pull / 500, 0.12))
                .position(center)
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func coverArt(pull: CGFloat, progress: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: profile.coverColors, startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(Color(red: 1, green: 0.88, blue: 0.62).opacity(0.9))
                .frame(width: 74, height: 74)
                .blur(radius: 2)
                .offset(x: 96, y: -64)
            Image(systemName: "mountain.2.fill")
                .font(.system(size: 210))
                .foregroundStyle(.black.opacity(0.22))
                .offset(x: -70, y: 40)
            Image(systemName: "mountain.2.fill")
                .font(.system(size: 150))
                .foregroundStyle(.black.opacity(0.3))
                .offset(x: 110, y: 36)
        }
        // Zooms as it stretches, blurs both when pulled and once it becomes the bar.
        .scaleEffect(1 + pull / 300, anchor: .bottom)
        .blur(radius: min(pull / 14, 10) + max(progress - 0.6, 0) * 25, opaque: true)
        .overlay(Color.black.opacity(0.32 * progress))
    }

    /// Full-width bar fill that also sits behind the status bar: the cover's
    /// colors, softened and dimmed, with a hairline at the bottom.
    private var compactBarBackground: some View {
        ZStack {
            LinearGradient(colors: profile.coverColors, startPoint: .leading, endPoint: .trailing)
            LinearGradient(colors: [.black.opacity(0.25), .black.opacity(0.45)], startPoint: .top, endPoint: .bottom)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(.white.opacity(0.12)).frame(height: 0.5)
        }
    }

    private func topBar(topInset: CGFloat, titleReveal: CGFloat, avatarSpace: CGFloat) -> some View {
        HStack(spacing: 12) {
            if let onBack {
                barButton("chevron.left", label: "Back", action: onBack)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(profile.name).font(.headline)
                Text(profile.postCount).font(.caption).opacity(0.8)
            }
            .foregroundStyle(.white)
            .padding(.leading, avatarSmall + 10)
            .opacity(titleReveal)
            .offset(y: (1 - titleReveal) * 14)
            .accessibilityHidden(titleReveal < 0.5)
            Spacer()
            barButton("magnifyingglass", label: "Search posts") {}
            barButton("ellipsis", label: "More") {}
        }
        .padding(.horizontal, 16)
        .frame(height: barHeight)
        .padding(.top, topInset)
    }

    private func barButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(.black.opacity(0.3)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func avatar(size: CGFloat, collapse: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: profile.avatarColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(profile.initials)
                .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        // The ring thins out as the avatar docks into the bar.
        .overlay(Circle().strokeBorder(Color(.systemBackground), lineWidth: 4 - 2.5 * collapse))
        .shadow(color: .black.opacity(0.18), radius: 8 - 4 * collapse, y: 4)
        .accessibilityHidden(true)
    }

    // MARK: Body

    private var info: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Spacer()
                followButton
            }
            .frame(height: 44)
            .padding(.top, 10)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(profile.name).font(.title2.bold())
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(.blue)
                        .accessibilityLabel("Verified")
                }
                Text(profile.handle).font(.subheadline).foregroundStyle(.secondary)
            }

            Text(profile.bio).font(.subheadline)

            HStack(spacing: 14) {
                Label(profile.location, systemImage: "mappin.and.ellipse")
                Label(profile.link, systemImage: "link").foregroundStyle(.tint)
                Label(profile.joined, systemImage: "calendar")
                    .lineLimit(1)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .labelStyle(StretchyProfileHeaderMetaLabelStyle())

            HStack(spacing: 22) {
                ForEach(profile.stats) { stat in
                    HStack(spacing: 4) {
                        Text(stat.value).font(.subheadline.bold()).monospacedDigit()
                        Text(stat.label).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    private var followButton: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { isFollowing.toggle() }
            onFollow(isFollowing)
        } label: {
            HStack(spacing: 6) {
                if isFollowing {
                    Image(systemName: "checkmark").transition(.scale.combined(with: .opacity))
                }
                Text(isFollowing ? "Following" : "Follow").contentTransition(.interpolate)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isFollowing ? Color.primary : Color(.systemBackground))
            .padding(.horizontal, 18)
            .frame(height: 36)
            .background(Capsule().fill(isFollowing ? Color(.secondarySystemFill) : Color.primary))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .medium), trigger: isFollowing)
    }

    private func tabBar(namespace: Namespace.ID) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(tabs, id: \.self) { tab in
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { selectedTab = tab }
                    } label: {
                        VStack(spacing: 10) {
                            Text(tab)
                                .font(.subheadline.weight(selectedTab == tab ? .semibold : .regular))
                                .foregroundStyle(selectedTab == tab ? Color.primary : Color.secondary)
                            ZStack {
                                if selectedTab == tab {
                                    Capsule()
                                        .fill(Color.accentColor)
                                        .matchedGeometryEffect(id: "underline", in: namespace)
                                }
                            }
                            .frame(width: 44, height: 3)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selectedTab == tab ? .isSelected : [])
                }
            }
            .padding(.top, 4)
            Divider()
        }
        .sensoryFeedback(.selection, trigger: selectedTab)
    }
}

private struct StretchyProfileHeaderMetaLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon
            configuration.title
        }
    }
}

// MARK: - Sample feed

/// A ready-made feed for each tab: posts, replies, a media grid and likes.
public struct StretchyProfileHeaderSampleFeed: View {
    let tab: String
    let profile: StretchyProfileHeaderProfile
    var posts: [StretchyProfileHeaderPost]

    public init(tab: String, profile: StretchyProfileHeaderProfile, posts: [StretchyProfileHeaderPost] = StretchyProfileHeaderPost.samples) {
        self.tab = tab
        self.profile = profile
        self.posts = posts
    }

    public var body: some View {
        switch tab {
        case "Media":
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 2) {
                ForEach(0..<15, id: \.self) { i in
                    let hue = Double(i % 5) * 0.11 + 0.02
                    LinearGradient(
                        colors: [Color(hue: hue, saturation: 0.45, brightness: 0.95), Color(hue: hue + 0.06, saturation: 0.7, brightness: 0.7)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        Image(systemName: ["camera.macro", "mountain.2.fill", "cup.and.saucer.fill", "figure.run", "building.columns.fill"][i % 5])
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .accessibilityHidden(true)
                }
            }
            .padding(.bottom, 40)
        default:
            let shown = tab == "Replies" ? posts.enumerated().filter { $0.offset % 2 == 1 }.map(\.element)
                : tab == "Likes" ? posts.reversed() : posts
            LazyVStack(spacing: 0) {
                ForEach(shown) { post in
                    row(post)
                    Divider().padding(.leading, 72)
                }
            }
            .padding(.bottom, 40)
        }
    }

    private func row(_ post: StretchyProfileHeaderPost) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(LinearGradient(colors: profile.avatarColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 40, height: 40)
                .overlay(Text(profile.initials).font(.caption.bold()).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Text(profile.name).font(.subheadline.bold())
                    Text("\(profile.handle) · \(post.time)").font(.subheadline).foregroundStyle(.secondary)
                }
                .lineLimit(1)
                Text(post.text).font(.subheadline)
                HStack(spacing: 28) {
                    Label("\(post.replies)", systemImage: "bubble.left")
                    Label("\(post.likes)", systemImage: "heart")
                    Image(systemName: "square.and.arrow.up")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Preview

#Preview("Stretchy Profile Header") {
    let profile = StretchyProfileHeaderProfile.samples[0]
    StretchyProfileHeader(profile: profile, onBack: {}) { tab in
        StretchyProfileHeaderSampleFeed(tab: tab, profile: profile)
    }
}
