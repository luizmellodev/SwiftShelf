import SwiftUI

// MARK: - Model

/// Which looping illustration an empty state plays.
public enum AnimatedEmptyStateIllustration: String, Hashable, CaseIterable {
    /// A magnifier sweeping over a stack of blank cards.
    case search
    /// A wifi glyph whose waves pulse out over radar rings.
    case offline
    /// A paper plane looping over an empty tray.
    case inbox
}

/// Copy, artwork and color for one `AnimatedEmptyState`.
public struct AnimatedEmptyStateContent: Identifiable, Hashable {
    public var id: String { title }
    public let illustration: AnimatedEmptyStateIllustration
    public let title: String
    public let message: String
    public let actionTitle: String
    public let actionImage: String
    public let tint: Color

    public init(
        illustration: AnimatedEmptyStateIllustration,
        title: String,
        message: String,
        actionTitle: String,
        actionImage: String,
        tint: Color
    ) {
        self.illustration = illustration
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.actionImage = actionImage
        self.tint = tint
    }

    public static let noResults = AnimatedEmptyStateContent(
        illustration: .search,
        title: "No results for “sourdough”",
        message: "Check the spelling or try a broader search, like “bread” or “baking”.",
        actionTitle: "Clear filters",
        actionImage: "line.3.horizontal.decrease",
        tint: .orange
    )

    public static let offline = AnimatedEmptyStateContent(
        illustration: .offline,
        title: "You’re offline",
        message: "We’ll sync your changes as soon as you’re back on Wi‑Fi or cellular.",
        actionTitle: "Try again",
        actionImage: "arrow.clockwise",
        tint: .blue
    )

    public static let inboxZero = AnimatedEmptyStateContent(
        illustration: .inbox,
        title: "Inbox zero",
        message: "Every thread is handled. Enjoy the quiet, new mail lands here.",
        actionTitle: "Compose",
        actionImage: "square.and.pencil",
        tint: .teal
    )

    public static let samples: [AnimatedEmptyStateContent] = [.noResults, .offline, .inboxZero]
}

// MARK: - Animated Empty State

/// A drop-in empty state: a looping illustration layered from SF Symbols,
/// a title, a message and one clear action.
///
/// Each illustration loops with `keyframeAnimator` / `PhaseAnimator` on its own
/// rhythm. Swapping `content` cross-fades the artwork with a blur and morphs
/// the copy. Loops pause when Reduce Motion is on.
public struct AnimatedEmptyState: View {
    let content: AnimatedEmptyStateContent
    let action: () -> Void

    @State private var taps = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ content: AnimatedEmptyStateContent, action: @escaping () -> Void = {}) {
        self.content = content
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 22) {
            AnimatedEmptyStateArtwork(illustration: content.illustration, tint: content.tint, animates: !reduceMotion)
                .frame(width: 200, height: 170)
                .id(content.illustration)
                .transition(.blurReplace.combined(with: .scale(0.85)))
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text(content.title)
                    .font(.title3.weight(.bold))
                    .multilineTextAlignment(.center)
                    .contentTransition(.interpolate)
                Text(content.message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            .frame(maxWidth: 300)
            .accessibilityElement(children: .combine)

            Button {
                taps += 1
                action()
            } label: {
                Label(content.actionTitle, systemImage: content.actionImage)
                    .font(.subheadline.weight(.semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 13)
                    .background(content.tint.gradient, in: Capsule())
                    .shadow(color: content.tint.opacity(0.3), radius: 12, y: 6)
            }
            .buttonStyle(AnimatedEmptyStatePressStyle())
        }
        .padding(24)
        .animation(.spring(response: 0.5, dampingFraction: 0.82), value: content)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
    }
}

/// Springy press-down for the action button.
struct AnimatedEmptyStatePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Artwork

struct AnimatedEmptyStateArtwork: View {
    let illustration: AnimatedEmptyStateIllustration
    let tint: Color
    let animates: Bool

    var body: some View {
        ZStack {
            // Soft halo shared by every illustration.
            Circle()
                .fill(RadialGradient(colors: [tint.opacity(0.22), tint.opacity(0)], center: .center, startRadius: 10, endRadius: 95))
            Circle()
                .fill(tint.opacity(0.08))
                .frame(width: 128, height: 128)

            switch illustration {
            case .search: AnimatedEmptyStateSearchArt(tint: tint, animates: animates)
            case .offline: AnimatedEmptyStateOfflineArt(tint: tint, animates: animates)
            case .inbox: AnimatedEmptyStateInboxArt(tint: tint, animates: animates)
            }
        }
    }
}

/// Magnifier sweeps a figure-eight over blank result cards, tilting as it goes.
struct AnimatedEmptyStateSearchArt: View {
    let tint: Color
    let animates: Bool

    private struct Pose { var x: CGFloat = -26; var y: CGFloat = -8; var angle: Double = -12; var scale: CGFloat = 1 }

    var body: some View {
        ZStack {
            VStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { row in
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(tint.opacity(0.25))
                            .frame(width: 18, height: 18)
                        VStack(alignment: .leading, spacing: 4) {
                            Capsule().fill(Color.primary.opacity(0.14)).frame(width: row == 1 ? 46 : 60, height: 5)
                            Capsule().fill(Color.primary.opacity(0.08)).frame(width: row == 2 ? 30 : 40, height: 5)
                        }
                    }
                    .padding(8)
                    .frame(width: 104, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
                }
            }

            Image(systemName: "magnifyingglass")
                .font(.system(size: 50, weight: .semibold))
                .foregroundStyle(tint.gradient)
                .shadow(color: tint.opacity(0.35), radius: 8, y: 4)
                .keyframeAnimator(initialValue: Pose(), repeating: animates) { view, pose in
                    view
                        .scaleEffect(pose.scale)
                        .rotationEffect(.degrees(pose.angle))
                        .offset(x: pose.x, y: pose.y)
                } keyframes: { _ in
                    KeyframeTrack(\.x) {
                        CubicKeyframe(26, duration: 0.8)
                        CubicKeyframe(24, duration: 0.5)
                        CubicKeyframe(-24, duration: 0.8)
                        CubicKeyframe(-26, duration: 0.5)
                    }
                    KeyframeTrack(\.y) {
                        CubicKeyframe(-14, duration: 0.8)
                        CubicKeyframe(18, duration: 0.5)
                        CubicKeyframe(14, duration: 0.8)
                        CubicKeyframe(-8, duration: 0.5)
                    }
                    KeyframeTrack(\.angle) {
                        CubicKeyframe(10, duration: 1.3)
                        CubicKeyframe(-12, duration: 1.3)
                    }
                    KeyframeTrack(\.scale) {
                        SpringKeyframe(1.08, duration: 0.65)
                        SpringKeyframe(1, duration: 0.65)
                        SpringKeyframe(1.08, duration: 0.65)
                        SpringKeyframe(1, duration: 0.65)
                    }
                }
        }
    }
}

/// Wi-Fi waves pulse outward over expanding radar rings, with a warning badge.
struct AnimatedEmptyStateOfflineArt: View {
    let tint: Color
    let animates: Bool

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { ring in
                Circle()
                    .stroke(tint.opacity(0.35), lineWidth: 1.5)
                    .frame(width: 70, height: 70)
                    .keyframeAnimator(initialValue: CGFloat(0), repeating: animates) { view, t in
                        view.scaleEffect(1 + t * 1.5).opacity(Double(1 - t))
                    } keyframes: { _ in
                        KeyframeTrack {
                            LinearKeyframe(0, duration: Double(ring) * 0.6)
                            CubicKeyframe(1, duration: 1.8)
                            LinearKeyframe(1, duration: Double(2 - ring) * 0.6)
                        }
                    }
            }

            Image(systemName: "wifi")
                .font(.system(size: 54, weight: .semibold))
                .foregroundStyle(tint.gradient)
                .symbolEffect(.variableColor.iterative.reversing, options: .repeat(.continuous), isActive: animates)

            Image(systemName: "exclamationmark")
                .font(.system(size: 13, weight: .black))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Color.red.gradient, in: Circle())
                .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 3))
                .offset(x: 34, y: 22)
                .phaseAnimator(animates ? [false, true] : [false]) { view, up in
                    view.scaleEffect(up ? 1.12 : 0.95)
                } animation: { up in
                    .spring(response: 0.45, dampingFraction: up ? 0.4 : 0.9).delay(up ? 0.9 : 0)
                }
        }
    }
}

/// A paper plane loops a lazy arc above an empty tray while sparkles twinkle.
struct AnimatedEmptyStateInboxArt: View {
    let tint: Color
    let animates: Bool

    private struct Flight { var x: CGFloat = -64; var y: CGFloat = 4; var angle: Double = -20; var opacity: Double = 0 }

    var body: some View {
        ZStack {
            Image(systemName: "tray")
                .font(.system(size: 60, weight: .regular))
                .foregroundStyle(tint.opacity(0.75))
                .offset(y: 30)

            ForEach(0..<3, id: \.self) { index in
                let spots: [(CGFloat, CGFloat)] = [(-58, -34), (54, -46), (62, 22)]
                Image(systemName: "sparkle")
                    .font(.system(size: [14, 11, 9][index], weight: .bold))
                    .foregroundStyle(tint.opacity(0.8))
                    .offset(x: spots[index].0, y: spots[index].1)
                    .phaseAnimator(animates ? [0.3, 1.0] : [1.0]) { view, scale in
                        view.scaleEffect(scale).opacity(scale)
                    } animation: { _ in
                        .easeInOut(duration: 0.7 + Double(index) * 0.25)
                    }
            }

            Image(systemName: "paperplane.fill")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(tint.gradient)
                .shadow(color: tint.opacity(0.3), radius: 6, y: 3)
                .keyframeAnimator(initialValue: Flight(), repeating: animates) { view, f in
                    view
                        .rotationEffect(.degrees(f.angle))
                        .offset(x: f.x, y: f.y)
                        .opacity(f.opacity)
                } keyframes: { _ in
                    KeyframeTrack(\.x) {
                        CubicKeyframe(-20, duration: 0.7)
                        CubicKeyframe(30, duration: 0.7)
                        CubicKeyframe(10, duration: 0.6)
                        CubicKeyframe(-30, duration: 0.6)
                        CubicKeyframe(70, duration: 0.8)
                    }
                    KeyframeTrack(\.y) {
                        CubicKeyframe(-30, duration: 0.7)
                        CubicKeyframe(-50, duration: 0.7)
                        CubicKeyframe(-74, duration: 0.6)
                        CubicKeyframe(-40, duration: 0.6)
                        CubicKeyframe(-70, duration: 0.8)
                    }
                    KeyframeTrack(\.angle) {
                        CubicKeyframe(-8, duration: 0.7)
                        CubicKeyframe(-40, duration: 0.7)
                        CubicKeyframe(-160, duration: 0.6)
                        CubicKeyframe(-330, duration: 0.6)
                        CubicKeyframe(-370, duration: 0.8)
                    }
                    KeyframeTrack(\.opacity) {
                        LinearKeyframe(1, duration: 0.3)
                        LinearKeyframe(1, duration: 2.6)
                        LinearKeyframe(0, duration: 0.5)
                    }
                }
        }
    }
}

// MARK: - Preview

#Preview("Animated Empty States") {
    @Previewable @State var index = 0
    VStack {
        Picker("State", selection: $index) {
            Text("No results").tag(0)
            Text("Offline").tag(1)
            Text("Inbox zero").tag(2)
        }
        .pickerStyle(.segmented)
        .padding()
        Spacer()
        AnimatedEmptyState(AnimatedEmptyStateContent.samples[index])
        Spacer()
    }
    .background(Color(.systemGroupedBackground))
}
