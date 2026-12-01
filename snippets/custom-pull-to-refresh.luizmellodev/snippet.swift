import SwiftUI

// MARK: - Model

/// One row of sample activity for `CustomPullToRefresh` previews and demos.
public struct CustomPullToRefreshItem: Identifiable, Equatable {
    public let id: UUID
    public let title: String
    public let subtitle: String
    public let systemImage: String
    public let color: Color
    public let time: String

    public init(title: String, subtitle: String, systemImage: String, color: Color, time: String) {
        self.id = UUID()
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.color = color
        self.time = time
    }

    public static let samples: [CustomPullToRefreshItem] = [
        .init(title: "Maya Chen", subtitle: "Shared “Q4 Roadmap” with you", systemImage: "doc.richtext.fill", color: .blue, time: "9:41"),
        .init(title: "Deploy succeeded", subtitle: "api-gateway · production · 2m 14s", systemImage: "checkmark.seal.fill", color: .green, time: "9:12"),
        .init(title: "Jonas Weber", subtitle: "Left 3 comments on Onboarding v2", systemImage: "text.bubble.fill", color: .orange, time: "8:55"),
        .init(title: "Calendar", subtitle: "Design review moved to 2:30 PM", systemImage: "calendar", color: .red, time: "8:20"),
        .init(title: "Payroll", subtitle: "November payslip is ready", systemImage: "banknote.fill", color: .mint, time: "Yesterday"),
        .init(title: "Priya Nair", subtitle: "Approved your pull request", systemImage: "hand.thumbsup.fill", color: .pink, time: "Yesterday"),
        .init(title: "Security", subtitle: "New sign-in from MacBook Pro", systemImage: "lock.shield.fill", color: .indigo, time: "Mon"),
        .init(title: "Linear", subtitle: "SHELF-212 moved to In Review", systemImage: "square.stack.3d.up.fill", color: .purple, time: "Mon"),
    ]

    /// Rows a refresh "fetches" in the preview and demo.
    public static let fresh: [CustomPullToRefreshItem] = [
        .init(title: "Alex Rivera", subtitle: "Invited you to “Launch Week”", systemImage: "person.crop.circle.badge.plus", color: .teal, time: "Now"),
        .init(title: "Build 418", subtitle: "TestFlight build is ready to test", systemImage: "airplane", color: .cyan, time: "Now"),
    ]
}

// MARK: - Custom Pull to Refresh

/// A scroll container with a hand-made pull-to-refresh indicator.
///
/// Overscroll is read with `onScrollGeometryChange`: as you pull, a liquid
/// droplet stretches and fills in proportion to the distance, and its arrow
/// flips with a haptic once you pass `threshold`. Releasing past it parks the
/// indicator, spins it while the async `onRefresh` runs, then shows a check,
/// plays a success haptic and springs closed.
public struct CustomPullToRefresh<Content: View, Trigger: Equatable>: View {
    var threshold: CGFloat
    var tint: Color
    var refreshTrigger: Trigger
    let onRefresh: () async -> Void
    let content: Content

    @State private var phase: CustomPullToRefreshPhase = .idle
    /// Scroll offset relative to the resting top. Negative while overscrolled.
    @State private var offset: CGFloat = 0
    /// Space held open at the top while refreshing.
    @State private var hold: CGFloat = 0
    /// A pull played without touch (from `refreshTrigger`).
    @State private var syntheticPull: CGFloat = 0
    @State private var isPullingProgrammatically = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let holdHeight: CGFloat = 72

    /// - Parameters:
    ///   - threshold: Pull distance (pt) needed to arm a refresh.
    ///   - tint: Indicator color.
    ///   - refreshTrigger: Changing this value plays a pull-and-release by
    ///     itself, handy for first-launch hints or demos.
    ///   - onRefresh: Async work to run. The indicator spins until it returns.
    public init(
        threshold: CGFloat = 90,
        tint: Color = .blue,
        refreshTrigger: Trigger,
        onRefresh: @escaping () async -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.threshold = threshold
        self.tint = tint
        self.refreshTrigger = refreshTrigger
        self.onRefresh = onRefresh
        self.content = content()
    }

    /// Distance pulled past the top edge.
    private var pull: CGFloat { max(0, -offset) + syntheticPull }
    /// Visible gap above the first row; the indicator is centered in it.
    private var gap: CGFloat { hold + syntheticPull - offset }
    private var progress: CGFloat { phase == .idle ? min(pull / threshold, 1) : 1 }
    private var armed: Bool { phase == .idle && pull >= threshold }

    public var body: some View {
        ScrollView {
            content
                .padding(.bottom, hold)
                .offset(y: hold + syntheticPull)
        }
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { _, value in
            offset = value
        }
        .onScrollPhaseChange { old, new in
            // A release is the moment the finger leaves an interacting scroll.
            if old == .interacting, new != .interacting, armed { begin() }
        }
        .overlay(alignment: .top) { indicatorLayer }
        .onChange(of: refreshTrigger) { playSyntheticPull() }
        .sensoryFeedback(.impact(weight: .light), trigger: armed) { _, new in new }
        .sensoryFeedback(.impact(weight: .medium), trigger: phase) { _, new in new == .refreshing }
        .sensoryFeedback(.success, trigger: phase) { _, new in new == .done }
    }

    // MARK: Indicator

    private var indicatorLayer: some View {
        let visible = max(gap, 0)
        let appear = min(visible / 56, 1)
        return CustomPullToRefreshIndicator(progress: progress, armed: armed, phase: phase, tint: tint, reduceMotion: reduceMotion)
            .scaleEffect(0.4 + 0.6 * appear)
            .opacity(Double(appear))
            .frame(height: holdHeight)
            .offset(y: visible / 2 - holdHeight / 2)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(accessibilityText)
            .accessibilityHidden(phase == .idle && pull == 0)
    }

    private var accessibilityText: String {
        switch phase {
        case .idle: armed ? "Release to refresh" : "Pull to refresh"
        case .refreshing: "Refreshing"
        case .done: "Up to date"
        }
    }

    // MARK: Logic

    private func begin() {
        guard phase == .idle else { return }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
            phase = .refreshing
            hold = holdHeight
            syntheticPull = 0
        }
        Task { @MainActor in
            await onRefresh()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { phase = .done }
            try? await Task.sleep(for: .seconds(0.7))
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                hold = 0
                phase = .idle
            }
        }
    }

    /// Eases a fake overscroll past the threshold, then releases it.
    private func playSyntheticPull() {
        guard phase == .idle, !isPullingProgrammatically else { return }
        isPullingProgrammatically = true
        Task { @MainActor in
            let target = threshold * 1.25
            let steps = 36
            for step in 1...steps {
                let t = CGFloat(step) / CGFloat(steps)
                syntheticPull = target * (1 - pow(1 - t, 3))
                try? await Task.sleep(for: .seconds(0.75 / Double(steps)))
            }
            try? await Task.sleep(for: .seconds(0.15))
            isPullingProgrammatically = false
            begin()
        }
    }
}

extension CustomPullToRefresh where Trigger == Int {
    /// Creates the container without a programmatic trigger.
    public init(
        threshold: CGFloat = 90,
        tint: Color = .blue,
        onRefresh: @escaping () async -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.init(threshold: threshold, tint: tint, refreshTrigger: 0, onRefresh: onRefresh, content: content)
    }
}

// MARK: - Indicator View

enum CustomPullToRefreshPhase: Equatable { case idle, refreshing, done }

/// The droplet: stretches with the pull, fills with liquid from the bottom,
/// then snaps round and spins while refreshing.
struct CustomPullToRefreshIndicator: View {
    let progress: CGFloat
    let armed: Bool
    let phase: CustomPullToRefreshPhase
    let tint: Color
    let reduceMotion: Bool

    private let size: CGFloat = 38

    private var isIdle: Bool { phase == .idle }
    /// Stretch grows with the pull and springs back to a circle once armed.
    private var stretch: CGFloat { isIdle && !armed ? progress : 0 }

    var body: some View {
        let width = size * (1 - 0.18 * stretch)
        let height = size * (1 + 0.55 * stretch)

        ZStack {
            Capsule().fill(tint.opacity(0.14))

            // Liquid fill rising with the pull.
            Capsule()
                .fill(LinearGradient(colors: [tint.opacity(0.85), tint], startPoint: .top, endPoint: .bottom))
                .mask(alignment: .bottom) {
                    Rectangle().frame(height: height * (isIdle ? progress : 1))
                }

            ring
            symbol
        }
        .frame(width: width, height: height)
        .shadow(color: tint.opacity(armed || !isIdle ? 0.35 : 0), radius: 10, y: 4)
        .animation(.spring(response: 0.3, dampingFraction: 0.55), value: armed)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: phase)
    }

    private var ring: some View {
        TimelineView(.animation(paused: phase != .refreshing || reduceMotion)) { context in
            let angle = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9 * 360
            Circle()
                .trim(from: 0, to: phase == .refreshing ? 0.7 : (phase == .done ? 1 : 0))
                .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(phase == .refreshing ? angle : -90))
                .frame(width: size + 10, height: size + 10)
        }
        .overlay {
            Circle()
                .stroke(tint.opacity(phase == .idle ? 0 : 0.5), lineWidth: 2.5)
                .frame(width: size + 10, height: size + 10)
        }
    }

    @ViewBuilder
    private var symbol: some View {
        let name: String = switch phase {
        case .idle: "arrow.down"
        case .refreshing: "arrow.triangle.2.circlepath"
        case .done: "checkmark"
        }
        Image(systemName: name)
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(progress > 0.55 || !isIdle ? Color.white : tint)
            .rotationEffect(.degrees(armed ? 180 : 0))
            .contentTransition(.symbolEffect(.replace))
            .symbolEffect(.bounce, value: phase == .done)
    }
}

// MARK: - Preview

private struct CustomPullToRefreshPreviewScreen: View {
    @State private var items = CustomPullToRefreshItem.samples
    @State private var pending = CustomPullToRefreshItem.fresh

    var body: some View {
        NavigationStack {
            CustomPullToRefresh(tint: .blue) {
                try? await Task.sleep(for: .seconds(1.4))
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                    items.insert(contentsOf: pending, at: 0)
                }
                // Fresh copies (new ids) so the next pull inserts again.
                pending = pending.map { .init(title: $0.title, subtitle: $0.subtitle, systemImage: $0.systemImage, color: $0.color, time: "Now") }
            } content: {
                LazyVStack(spacing: 0) {
                    ForEach(items) { item in
                        CustomPullToRefreshPreviewRow(item: item)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
            }
            .navigationTitle("Activity")
        }
    }
}

private struct CustomPullToRefreshPreviewRow: View {
    let item: CustomPullToRefreshItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(item.color.gradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.subheadline.weight(.semibold))
                Text(item.subtitle).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Text(item.time).font(.caption).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Custom Pull to Refresh") {
    CustomPullToRefreshPreviewScreen()
}
