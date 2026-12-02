import SwiftUI

// MARK: - Model

/// One photo in a post. Artwork is a mesh gradient plus an SF Symbol, so the
/// snippet needs no image assets — swap `PostCardSlideView` for your own image view.
public struct PostCardSlide: Identifiable, Hashable {
    public let id = UUID()
    let systemImage: String
    /// 3 colors, spread over a 3×3 mesh gradient.
    let colors: [Color]

    public init(systemImage: String, colors: [Color]) {
        precondition(colors.count == 3, "PostCardSlide needs 3 colors.")
        self.systemImage = systemImage
        self.colors = colors
    }
}

public struct PostCardPost: Identifiable {
    public let id: String
    let author: String
    let handle: String
    let location: String
    let avatarColors: [Color]
    let slides: [PostCardSlide]
    let caption: String
    let likes: Int
    let comments: Int
    let timeAgo: String
    /// Handles shown in the "Liked by" row; the first one is named.
    let likedBy: [String]

    public init(
        author: String,
        handle: String,
        location: String,
        avatarColors: [Color],
        slides: [PostCardSlide],
        caption: String,
        likes: Int,
        comments: Int,
        timeAgo: String,
        likedBy: [String]
    ) {
        precondition(!slides.isEmpty, "PostCardPost needs at least one slide.")
        self.id = handle + caption
        self.author = author
        self.handle = handle
        self.location = location
        self.avatarColors = avatarColors
        self.slides = slides
        self.caption = caption
        self.likes = likes
        self.comments = comments
        self.timeAgo = timeAgo
        self.likedBy = likedBy
    }
}

// MARK: - Card

/// A social post card: swipe through the photos (page dots on the photo and a
/// "2/3" badge follow along), double-tap a photo for the big heart pop that also fills the
/// like button, and watch the like count and "Liked by" row roll over.
public struct PostCard: View {
    let post: PostCardPost
    var imageAspect: CGFloat
    var accent: Color
    /// Change this value to play a double-tap like programmatically (demos, hints, UI tests).
    var doubleTapTrigger: Int
    var onLike: (Bool) -> Void
    var onSave: (Bool) -> Void
    var onComment: () -> Void

    @State private var liked = false
    @State private var saved = false
    @State private var page: Int? = 0
    /// Bumps once per double-tap; replays the heart pop.
    @State private var popCount = 0
    @State private var likeHaptic = 0

    public init(
        post: PostCardPost,
        imageAspect: CGFloat = 5 / 4,
        accent: Color = Color(red: 1.0, green: 0.19, blue: 0.33),
        doubleTapTrigger: Int = 0,
        onLike: @escaping (Bool) -> Void = { _ in },
        onSave: @escaping (Bool) -> Void = { _ in },
        onComment: @escaping () -> Void = {}
    ) {
        self.post = post
        self.imageAspect = imageAspect
        self.accent = accent
        self.doubleTapTrigger = doubleTapTrigger
        self.onLike = onLike
        self.onSave = onSave
        self.onComment = onComment
    }

    private var likeCount: Int { post.likes + (liked ? 1 : 0) }
    private var currentPage: Int { page ?? 0 }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            carousel
            actions
            details
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 16, y: 6)
        .onChange(of: doubleTapTrigger) { _, _ in doubleTapLike() }
        .sensoryFeedback(.impact(weight: .medium), trigger: likeHaptic)
        .sensoryFeedback(.selection, trigger: page)
        .sensoryFeedback(.impact(weight: .light), trigger: saved)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            PostCardAvatar(name: post.author, colors: post.avatarColors, size: 36, ringed: true)
            VStack(alignment: .leading, spacing: 1) {
                Text(post.handle)
                    .font(.subheadline.weight(.semibold))
                Text(post.location)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {} label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More options")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: Carousel

    private var carousel: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(Array(post.slides.enumerated()), id: \.offset) { index, slide in
                    PostCardSlideView(slide: slide)
                        .containerRelativeFrame(.horizontal)
                        .id(index)
                        .accessibilityLabel("Photo \(index + 1) of \(post.slides.count)")
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $page)
        .scrollIndicators(.hidden)
        .aspectRatio(1 / imageAspect, contentMode: .fit)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { doubleTapLike() }
        .overlay {
            PostCardHeartPop(trigger: popCount, accent: accent)
                .allowsHitTesting(false)
        }
        // Page dots float over the photo's bottom edge, apart from the action icons.
        .overlay(alignment: .bottom) {
            if post.slides.count > 1 {
                PostCardPageDots(count: post.slides.count, current: currentPage)
                    .padding(.bottom, 12)
            }
        }
        .overlay(alignment: .topTrailing) {
            if post.slides.count > 1 {
                Text("\(currentPage + 1)/\(post.slides.count)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(currentPage)))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.45), in: Capsule())
                    .padding(12)
                    .animation(.snappy, value: currentPage)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityAction(named: "Like") { doubleTapLike() }
    }

    // MARK: Actions

    private var actions: some View {
        HStack(spacing: 16) {
            Button(action: toggleLike) {
                HStack(spacing: 6) {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(Self.iconFont)
                        .foregroundStyle(liked ? accent : .primary)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: liked)
                        .frame(width: Self.iconBox, height: Self.iconBox)
                    Text(likeCount.formatted())
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(likeCount)))
                }
            }
            .accessibilityLabel(liked ? "Unlike" : "Like")
            .accessibilityValue("\(likeCount) likes")

            Button(action: onComment) {
                HStack(spacing: 6) {
                    Image(systemName: "message")
                        .font(Self.iconFont)
                        .frame(width: Self.iconBox, height: Self.iconBox)
                    Text(post.comments.formatted())
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                }
            }
            .accessibilityLabel("Comments")
            .accessibilityValue("\(post.comments)")

            Button {} label: {
                Image(systemName: "paperplane")
                    .font(Self.iconFont)
                    .frame(width: Self.iconBox, height: Self.iconBox)
            }
            .accessibilityLabel("Share")

            Spacer()

            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { saved.toggle() }
                onSave(saved)
            } label: {
                Image(systemName: saved ? "bookmark.fill" : "bookmark")
                    .font(Self.iconFont)
                    .frame(width: Self.iconBox, height: Self.iconBox)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: saved)
            }
            .accessibilityLabel(saved ? "Remove from saved" : "Save")
        }
        .foregroundStyle(.primary)
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
        .frame(height: 50)
    }

    /// One size and weight for every action icon, each in the same square box,
    /// so outline and filled symbols line up and never shift the row.
    private static let iconFont = Font.system(size: 22, weight: .regular)
    private static let iconBox: CGFloat = 28

    // MARK: Details

    private var details: some View {
        VStack(alignment: .leading, spacing: 8) {
            likedByRow
            Text("\(Text(post.handle).fontWeight(.semibold)) \(post.caption)")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onComment) {
                Text("View all \(post.comments.formatted()) comments")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            Text(post.timeAgo.uppercased())
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 16)
    }

    /// Your avatar slides into the stack and the copy switches to
    /// "Liked by you and N others" the moment you like the post.
    private var likedByRow: some View {
        let others = max(likeCount - 1, 0)
        let firstName = liked ? "you" : (post.likedBy.first ?? "")
        return HStack(spacing: 8) {
            HStack(spacing: -8) {
                if liked {
                    PostCardAvatar(name: "Me", colors: [accent, .orange], size: 22, ringed: false)
                        .overlay(Circle().strokeBorder(Color(.secondarySystemGroupedBackground), lineWidth: 2))
                        .transition(.scale.combined(with: .opacity))
                }
                ForEach(Array(post.likedBy.prefix(liked ? 2 : 3).enumerated()), id: \.element) { i, handle in
                    PostCardAvatar(name: handle, colors: PostCardAvatar.palette(i), size: 22, ringed: false)
                        .overlay(Circle().strokeBorder(Color(.secondarySystemGroupedBackground), lineWidth: 2))
                        .transition(.scale.combined(with: .opacity))
                }
            }
            Text("Liked by \(Text(firstName).fontWeight(.semibold)) and \(Text("\(others.formatted()) others").fontWeight(.semibold))")
                .font(.footnote)
                .contentTransition(.numericText(value: Double(others)))
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Logic

    /// Double-tap only ever likes (never unlikes), but always pops the heart.
    private func doubleTapLike() {
        popCount += 1
        likeHaptic += 1
        guard !liked else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { liked = true }
        onLike(true)
    }

    private func toggleLike() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { liked.toggle() }
        likeHaptic += 1
        onLike(liked)
    }
}

// MARK: - Heart Pop

private struct PostCardPopFrame {
    var scale: CGFloat = 0
    var opacity: Double = 0
    var tilt: Double = -14
    /// Ring + sparks, 0 → 1.
    var burst: CGFloat = 0
}

/// The big white heart: overshoots in with a little twist, throws a ring and a
/// handful of sparks, holds, then shrinks away. Ends invisible, so it can
/// replay on every trigger.
private struct PostCardHeartPop: View {
    let trigger: Int
    let accent: Color

    var body: some View {
        KeyframeAnimator(initialValue: PostCardPopFrame(), trigger: trigger) { f in
            ZStack {
                Circle()
                    .strokeBorder(.white, lineWidth: 6 * (1 - f.burst))
                    .frame(width: 120, height: 120)
                    .scaleEffect(0.5 + f.burst * 1.1)
                    .opacity(f.burst > 0 && f.burst < 1 ? Double(1 - f.burst) : 0)

                ForEach(0..<8, id: \.self) { i in
                    let angle = CGFloat(i) / 8 * 2 * .pi
                    let distance: CGFloat = 60 + 40 * f.burst
                    Capsule()
                        .fill(i.isMultiple(of: 2) ? Color.white : accent)
                        .frame(width: 4, height: 14)
                        .rotationEffect(.radians(angle + .pi / 2))
                        .offset(x: cos(angle) * distance, y: sin(angle) * distance)
                        .opacity(f.burst > 0 && f.burst < 1 ? Double(1 - f.burst) : 0)
                }

                Image(systemName: "heart.fill")
                    .font(.system(size: 96))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 16, y: 6)
                    .scaleEffect(f.scale)
                    .rotationEffect(.degrees(f.tilt))
                    .opacity(f.opacity)
            }
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                SpringKeyframe(1.22, duration: 0.18, spring: .snappy)
                SpringKeyframe(0.94, duration: 0.12)
                SpringKeyframe(1.0, duration: 0.14)
                LinearKeyframe(1.0, duration: 0.36)
                CubicKeyframe(0.0, duration: 0.2)
            }
            KeyframeTrack(\.opacity) {
                LinearKeyframe(1, duration: 0.05)
                LinearKeyframe(1, duration: 0.8)
                CubicKeyframe(0, duration: 0.15)
            }
            KeyframeTrack(\.tilt) {
                SpringKeyframe(0, duration: 0.4, spring: .bouncy)
                LinearKeyframe(0, duration: 0.6)
                LinearKeyframe(-14, duration: 0.01)
            }
            KeyframeTrack(\.burst) {
                LinearKeyframe(0, duration: 0.08)
                CubicKeyframe(1, duration: 0.45)
                LinearKeyframe(1, duration: 0.47)
                LinearKeyframe(0, duration: 0.01)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Pieces

private struct PostCardSlideView: View {
    let slide: PostCardSlide

    var body: some View {
        let c = slide.colors
        MeshGradient(
            width: 3, height: 3,
            points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.55, 0.42], [1, 0.5], [0, 1], [0.5, 1], [1, 1]],
            colors: [c[0], c[1], c[2], c[1], c[2], c[0], c[2], c[0], c[1]]
        )
        .overlay {
            Image(systemName: slide.systemImage)
                .font(.system(size: 120, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.white.opacity(0.92))
                .shadow(color: .black.opacity(0.18), radius: 30, y: 10)
        }
    }
}

/// Page dots on a small dark pill over the photo: the current dot is solid
/// white and stretches into a short capsule, the others are dimmed.
private struct PostCardPageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(.white.opacity(i == current ? 1 : 0.5))
                    .frame(width: i == current ? 14 : 6, height: 6)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.black.opacity(0.3), in: Capsule())
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: current)
        .accessibilityElement()
        .accessibilityLabel("Photo \(current + 1) of \(count)")
    }
}

private struct PostCardAvatar: View {
    let name: String
    let colors: [Color]
    let size: CGFloat
    let ringed: Bool

    static func palette(_ i: Int) -> [Color] {
        [[.teal, .blue], [.orange, .pink], [.green, .mint], [.indigo, .cyan]][i % 4]
    }

    private var initials: String {
        let parts = name.split(whereSeparator: { $0 == " " || $0 == "." || $0 == "_" })
        return parts.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }

    var body: some View {
        Circle()
            .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                Text(initials)
                    .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
            .padding(ringed ? 3 : 0)
            .overlay {
                if ringed {
                    Circle().strokeBorder(
                        AngularGradient(colors: [.yellow, .orange, .pink, .orange, .yellow], center: .center),
                        lineWidth: 2
                    )
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Sample Data

public extension PostCardPost {
    static let samples: [PostCardPost] = {
        func hsb(_ h: Double, _ s: Double, _ b: Double) -> Color { Color(hue: h, saturation: s, brightness: b) }
        return [
            PostCardPost(
                author: "Sofia Marin",
                handle: "sofia.marin",
                location: "Lisbon, Portugal",
                avatarColors: [hsb(0.07, 0.6, 0.95), hsb(0.97, 0.5, 0.85)],
                slides: [
                    .init(systemImage: "tram.fill", colors: [hsb(0.13, 0.7, 0.98), hsb(0.55, 0.45, 0.9), hsb(0.1, 0.55, 0.95)]),
                    .init(systemImage: "sun.horizon.fill", colors: [hsb(0.05, 0.6, 0.98), hsb(0.93, 0.4, 0.8), hsb(0.6, 0.45, 0.6)]),
                    .init(systemImage: "cup.and.saucer.fill", colors: [hsb(0.08, 0.45, 0.85), hsb(0.06, 0.3, 0.95), hsb(0.04, 0.55, 0.6)]),
                ],
                caption: "Three days of tiles, trams and far too many pastéis de nata.",
                likes: 1_284,
                comments: 48,
                timeAgo: "2 hours ago",
                likedBy: ["joana.ribeiro", "leo.park", "maya.chen"]
            ),
        ]
    }()
}

// MARK: - Preview

#Preview("Post Card") {
    @Previewable @State var trigger = 0
    ScrollView {
        PostCard(post: PostCardPost.samples[0], doubleTapTrigger: trigger)
            .padding(16)
    }
    .background(Color(.systemGroupedBackground))
    .task {
        try? await Task.sleep(for: .seconds(0.8))
        trigger += 1
    }
}
