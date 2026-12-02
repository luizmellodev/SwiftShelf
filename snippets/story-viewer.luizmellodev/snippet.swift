import SwiftUI

// MARK: - Model

/// One frame inside a user's story. Artwork is a mesh gradient plus an SF Symbol,
/// so the snippet needs no image assets — swap `StoryViewerFrame` for your own media view.
public struct StoryViewerStory: Identifiable, Hashable {
    public let id = UUID()
    let systemImage: String
    /// 9 colors for a 3×3 mesh gradient.
    let colors: [Color]
    let caption: String
    let timeAgo: String

    public init(systemImage: String, colors: [Color], caption: String, timeAgo: String) {
        precondition(colors.count == 9, "StoryViewerStory needs 9 colors (3×3 mesh).")
        self.systemImage = systemImage
        self.colors = colors
        self.caption = caption
        self.timeAgo = timeAgo
    }
}

public struct StoryViewerUser: Identifiable, Hashable {
    public let id: String
    let name: String
    /// Ring + avatar gradient.
    let accent: [Color]
    let stories: [StoryViewerStory]

    public init(name: String, accent: [Color], stories: [StoryViewerStory]) {
        self.id = name
        self.name = name
        self.accent = accent
        self.stories = stories
    }

    var initials: String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }
}

// MARK: - Tray

/// A row of story avatars. Tapping one zooms the full-screen viewer out of that
/// avatar (native iOS 18 zoom transition). Swiping between people turns a 3D cube,
/// and dismissing — by the close button or by swiping down — zooms back into the
/// avatar of whoever you were watching. Watched rings turn gray.
public struct StoryViewerTray: View {
    let users: [StoryViewerUser]
    var storyDuration: Double

    @Namespace private var zoom
    @State private var presented: StoryViewerPresentation?
    /// Who's on screen in the viewer; the dismiss zooms back into their avatar.
    @State private var currentID: String?
    @State private var seen: Set<String> = []

    public init(users: [StoryViewerUser], storyDuration: Double = 4) {
        self.users = users
        self.storyDuration = storyDuration
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 14) {
                ForEach(users) { user in
                    Button {
                        currentID = user.id
                        presented = StoryViewerPresentation(id: user.id)
                    } label: {
                        VStack(spacing: 6) {
                            StoryViewerAvatar(user: user, size: 64, ring: seen.contains(user.id) ? .seen : .unseen)
                                .matchedTransitionSource(id: user.id, in: zoom) { source in
                                    source.clipShape(RoundedRectangle(cornerRadius: 36))
                                }
                            Text(user.name.split(separator: " ").first.map(String.init) ?? user.name)
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .frame(width: 72)
                        }
                    }
                    .buttonStyle(StoryViewerPressStyle())
                    .accessibilityLabel("\(user.name)'s story\(seen.contains(user.id) ? ", watched" : "")")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        .scrollIndicators(.hidden)
        .fullScreenCover(item: $presented) { start in
            StoryViewerPager(
                users: users,
                startID: start.id,
                storyDuration: storyDuration,
                currentID: $currentID,
                onSeen: { seen.insert($0) }
            )
            .navigationTransition(.zoom(sourceID: currentID ?? start.id, in: zoom))
        }
    }
}

private struct StoryViewerPresentation: Identifiable {
    let id: String
}

// MARK: - Pager

/// Full-screen, horizontally paging viewer. Each page is one person; pages turn
/// like the faces of a cube.
private struct StoryViewerPager: View {
    let users: [StoryViewerUser]
    let startID: String
    let storyDuration: Double
    @Binding var currentID: String?
    let onSeen: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var scrolledID: String?
    /// Vertical drag for swipe-down-to-dismiss.
    @State private var dragY: CGFloat = 0

    private var dragProgress: CGFloat { min(max(dragY, 0) / 400, 1) }

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(users) { user in
                    StoryViewerUserPage(
                        user: user,
                        isActive: scrolledID == user.id,
                        isHeld: dragY > 0,
                        storyDuration: storyDuration,
                        onFinished: { advance(from: user.id) },
                        onBackPastStart: { retreat(from: user.id) },
                        onClose: { dismiss() }
                    )
                    .containerRelativeFrame([.horizontal, .vertical])
                    .visualEffect { content, proxy in
                        // Cube turn: each face hinges on the edge it shares with the center face.
                        let width = max(proxy.size.width, 1)
                        let progress = proxy.frame(in: .scrollView(axis: .horizontal)).minX / width
                        let clamped = min(max(progress, -1), 1)
                        return content.rotation3DEffect(
                            .degrees(Double(clamped) * 72),
                            axis: (x: 0, y: 1, z: 0),
                            anchor: clamped > 0 ? .leading : .trailing,
                            perspective: 0.6
                        )
                    }
                    .id(user.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition(id: $scrolledID)
        .scrollDisabled(dragY > 0)
        .background(.black)
        // Follows the finger down and shrinks into a card; on release the zoom
        // transition carries it back into the avatar.
        .clipShape(RoundedRectangle(cornerRadius: dragY > 0 ? 40 : 0, style: .continuous))
        .scaleEffect(1 - dragProgress * 0.3)
        .offset(y: dragY * 0.6)
        .simultaneousGesture(
            DragGesture(minimumDistance: 14)
                .onChanged { value in
                    let t = value.translation
                    guard dragY > 0 || (t.height > 0 && t.height > abs(t.width) * 1.4) else { return }
                    dragY = max(0, t.height)
                }
                .onEnded { value in
                    guard dragY > 0 else { return }
                    if dragY > 140 || value.predictedEndTranslation.height > 500 {
                        dismiss()
                    } else {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { dragY = 0 }
                    }
                }
        )
        .presentationBackground(.black.opacity(1 - dragProgress))
        .ignoresSafeArea()
        .statusBarHidden()
        .onAppear { scrolledID = startID }
        .onChange(of: scrolledID) { _, id in
            guard let id else { return }
            currentID = id
            onSeen(id)
        }
        .sensoryFeedback(.selection, trigger: scrolledID)
    }

    private func advance(from id: String) {
        guard let index = users.firstIndex(where: { $0.id == id }), index + 1 < users.count else {
            dismiss()
            return
        }
        withAnimation(.smooth(duration: 0.45)) { scrolledID = users[index + 1].id }
    }

    private func retreat(from id: String) {
        guard let index = users.firstIndex(where: { $0.id == id }), index > 0 else { return }
        withAnimation(.smooth(duration: 0.45)) { scrolledID = users[index - 1].id }
    }
}

// MARK: - User Page

private struct StoryViewerUserPage: View {
    let user: StoryViewerUser
    let isActive: Bool
    /// The viewer is being dragged down; playback pauses.
    let isHeld: Bool
    let storyDuration: Double
    let onFinished: () -> Void
    let onBackPastStart: () -> Void
    let onClose: () -> Void

    @State private var index = 0
    @State private var progress: Double = 0
    @State private var isPaused = false
    @State private var liked = false

    private var story: StoryViewerStory { user.stories[min(index, user.stories.count - 1)] }

    var body: some View {
        ZStack {
            StoryViewerFrame(story: story, progress: progress)
                .id(story.id)
                .transition(.opacity.animation(.easeOut(duration: 0.18)))

            // Tap left/right thirds to step; press and hold anywhere to pause.
            HStack(spacing: 0) {
                tapZone(action: previous).frame(maxWidth: .infinity)
                tapZone(action: next).frame(maxWidth: .infinity).layoutPriority(1)
            }

            VStack(spacing: 0) {
                header
                Spacer()
                footer
            }
            .opacity(isPaused ? 0 : 1)
            .animation(.easeInOut(duration: 0.2), value: isPaused)
        }
        .clipShape(RoundedRectangle(cornerRadius: isActive ? 0 : 24, style: .continuous))
        .task(id: isActive) {
            guard isActive else { return }
            await play()
        }
        .onChange(of: isActive) { _, active in
            // Coming back to someone restarts their current frame, like Instagram.
            if active { progress = 0 }
        }
    }

    private func tapZone(action: @escaping () -> Void) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
            .onLongPressGesture(minimumDuration: 0.2, maximumDistance: 30) {
            } onPressingChanged: { pressing in
                isPaused = pressing
            }
    }

    // MARK: Chrome

    private var header: some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(Array(user.stories.enumerated()), id: \.element.id) { i, _ in
                    GeometryReader { geo in
                        Capsule()
                            .fill(.white.opacity(0.3))
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(.white)
                                    .frame(width: geo.size.width * fill(for: i))
                            }
                    }
                    .frame(height: 2.5)
                }
            }

            HStack(spacing: 10) {
                StoryViewerAvatar(user: user, size: 34, ring: .none)
                Text(user.name)
                    .font(.subheadline.weight(.semibold))
                Text(story.timeAgo)
                    .font(.subheadline)
                    .opacity(0.7)
                    .contentTransition(.numericText())
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Close")
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.top, 58)
        .shadow(color: .black.opacity(0.25), radius: 6)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(story.caption)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.3), radius: 8)
                .id(story.caption)
                .transition(.blurReplace)

            HStack(spacing: 12) {
                Text("Send message")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .overlay(Capsule().strokeBorder(.white.opacity(0.6), lineWidth: 1))

                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { liked.toggle() }
                } label: {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(liked ? .red : .white)
                        .scaleEffect(liked ? 1.15 : 1)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 44, height: 44)
                }
                .sensoryFeedback(.impact(weight: .light), trigger: liked)
                .accessibilityLabel(liked ? "Unlike" : "Like")
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 34)
    }

    private func fill(for i: Int) -> Double {
        if i < index { return 1 }
        if i > index { return 0 }
        return progress
    }

    // MARK: Playback

    private func play() async {
        let tick = 1.0 / 60
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(tick))
            guard !isPaused, !isHeld else { continue }
            progress = min(1, progress + tick / storyDuration)
            if progress >= 1 { next() }
        }
    }

    private func next() {
        if index + 1 < user.stories.count {
            withAnimation(.easeOut(duration: 0.18)) { index += 1 }
            progress = 0
        } else {
            progress = 1
            onFinished()
        }
    }

    private func previous() {
        if index > 0 {
            withAnimation(.easeOut(duration: 0.18)) { index -= 1 }
            progress = 0
        } else if progress < 0.15 {
            onBackPastStart()
        } else {
            progress = 0
        }
    }
}

// MARK: - Pieces

private struct StoryViewerFrame: View {
    let story: StoryViewerStory
    let progress: Double

    var body: some View {
        ZStack {
            MeshGradient(
                width: 3, height: 3,
                points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.6, 0.4], [1, 0.5], [0, 1], [0.5, 1], [1, 1]],
                colors: story.colors
            )
            Image(systemName: story.systemImage)
                .font(.system(size: 150, weight: .bold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.white.opacity(0.95))
                .shadow(color: .white.opacity(0.4), radius: 40)
                // Slow Ken Burns drift while the frame plays.
                .scaleEffect(1 + 0.08 * progress)
                .offset(y: -40 - 20 * progress)
            LinearGradient(colors: [.black.opacity(0.35), .clear, .clear, .black.opacity(0.45)], startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
    }
}

private enum StoryViewerRing { case unseen, seen, none }

private struct StoryViewerAvatar: View {
    let user: StoryViewerUser
    let size: CGFloat
    let ring: StoryViewerRing

    var body: some View {
        Circle()
            .fill(LinearGradient(colors: user.accent, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                Text(user.initials)
                    .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
            .padding(ring == .none ? 0 : 4)
            .overlay {
                switch ring {
                case .unseen:
                    Circle().strokeBorder(
                        AngularGradient(colors: [.yellow, .orange, .pink, .purple, .orange, .yellow], center: .center),
                        lineWidth: 2.5
                    )
                case .seen:
                    Circle().strokeBorder(Color(.systemGray4), lineWidth: 1.5)
                case .none:
                    EmptyView()
                }
            }
            .animation(.easeInOut(duration: 0.3), value: ring == .seen)
    }
}

private struct StoryViewerPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Sample Data

public extension StoryViewerUser {
    static let samples: [StoryViewerUser] = {
        func mesh(_ a: Color, _ b: Color, _ c: Color) -> [Color] { [a, b, c, b, c, a, c, a, b] }
        return [
            StoryViewerUser(name: "Maya Chen", accent: [.orange, .pink], stories: [
                .init(systemImage: "sun.horizon.fill", colors: mesh(.orange, .pink, .purple), caption: "Sunrise run done ☀️", timeAgo: "2h"),
                .init(systemImage: "cup.and.saucer.fill", colors: mesh(.brown, .orange, .yellow), caption: "Best flat white in town", timeAgo: "1h"),
                .init(systemImage: "laptopcomputer", colors: mesh(.indigo, .blue, .teal), caption: "Shipping day 🚀", timeAgo: "12m"),
            ]),
            StoryViewerUser(name: "Leo Park", accent: [.teal, .blue], stories: [
                .init(systemImage: "mountain.2.fill", colors: mesh(.teal, .blue, .indigo), caption: "Made it to the top", timeAgo: "5h"),
                .init(systemImage: "tent.fill", colors: mesh(.green, .teal, .blue), caption: "Camp for the night", timeAgo: "3h"),
            ]),
            StoryViewerUser(name: "Ava Rossi", accent: [.purple, .indigo], stories: [
                .init(systemImage: "music.note", colors: mesh(.purple, .pink, .indigo), caption: "New track drops Friday", timeAgo: "40m"),
                .init(systemImage: "headphones", colors: mesh(.indigo, .purple, .blue), caption: "Studio session", timeAgo: "20m"),
            ]),
            StoryViewerUser(name: "Noah Kim", accent: [.green, .mint], stories: [
                .init(systemImage: "leaf.fill", colors: mesh(.green, .mint, .teal), caption: "Garden's finally blooming", timeAgo: "6h"),
            ]),
            StoryViewerUser(name: "Zoe Silva", accent: [.red, .orange], stories: [
                .init(systemImage: "flame.fill", colors: mesh(.red, .orange, .yellow), caption: "Taco Tuesday 🌮", timeAgo: "1h"),
                .init(systemImage: "party.popper.fill", colors: mesh(.pink, .red, .orange), caption: "Surprise party!", timeAgo: "15m"),
            ]),
        ]
    }()
}

// MARK: - Preview

#Preview("Story Viewer") {
    NavigationStack {
        ScrollView {
            StoryViewerTray(users: StoryViewerUser.samples)
            Divider()
        }
        .navigationTitle("Feed")
    }
}
