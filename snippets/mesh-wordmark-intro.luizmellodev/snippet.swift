import SwiftUI

// MARK: - Mesh Wordmark Intro

/// How the intro hands off to the content once the wordmark has played.
public enum MeshWordmarkIntroHandoff: String, CaseIterable, Identifiable {
    /// The screen splits down the middle and both halves slide away.
    case curtain
    /// The wordmark rushes toward the viewer and dissolves.
    case zoom
    public var id: String { rawValue }
}

/// An app intro over a slowly drifting `MeshGradient`. The wordmark's letters
/// rise in one by one (offset + blur + opacity, with a light haptic tick each),
/// the tagline fades up, then the intro hands off to your content with either a
/// curtain (the screen splits down the middle and parts) or a zoom-through.
///
/// Plays once per view identity; give it a new `.id` to replay.
public struct MeshWordmarkIntro<Content: View>: View {
    public typealias Handoff = MeshWordmarkIntroHandoff

    let wordmark: String
    let tagline: String
    var colors: [Color]
    var handoff: Handoff
    var onFinished: () -> Void
    let content: Content

    private enum Phase: Equatable { case intro, leaving, done }

    @State private var phase: Phase = .intro
    @State private var shownLetters = 0
    @State private var taglineVisible = false
    @State private var started = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        wordmark: String = "atlas",
        tagline: String = "Plan less. Wander more.",
        colors: [Color] = MeshWordmarkIntroPalette.ocean,
        handoff: Handoff = .curtain,
        onFinished: @escaping () -> Void = {},
        @ViewBuilder content: () -> Content
    ) {
        self.wordmark = wordmark
        self.tagline = tagline
        // A 3×3 mesh needs exactly 9 colors; pad or trim whatever was passed.
        let base = colors.isEmpty ? MeshWordmarkIntroPalette.ocean : colors
        self.colors = (0..<9).map { base[$0 % base.count] }
        self.handoff = handoff
        self.onFinished = onFinished
        self.content = content()
    }

    private var leaving: Bool { phase != .intro }

    public var body: some View {
        ZStack {
            content
                .scaleEffect(leaving ? 1 : 0.92)
                .opacity(leaving ? 1 : 0.4)
                .allowsHitTesting(phase == .done)
                .accessibilityHidden(phase != .done)

            if phase != .done {
                GeometryReader { proxy in
                    let w = proxy.size.width
                    switch handoff {
                    case .zoom:
                        introLayer
                            .scaleEffect(leaving ? 2.8 : 1)
                            .blur(radius: leaving ? 10 : 0)
                            .opacity(leaving ? 0 : 1)
                    case .curtain:
                        ZStack {
                            introLayer
                                .mask(alignment: .leading) { Rectangle().frame(width: w / 2) }
                                .shadow(color: .black.opacity(leaving ? 0.35 : 0), radius: 24)
                                .offset(x: leaving ? -w * 0.6 : 0)
                            introLayer
                                .mask(alignment: .trailing) { Rectangle().frame(width: w / 2) }
                                .shadow(color: .black.opacity(leaving ? 0.35 : 0), radius: 24)
                                .offset(x: leaving ? w * 0.6 : 0)
                        }
                    }
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(wordmark). \(tagline)")
            }
        }
        .sensoryFeedback(trigger: shownLetters) { _, new in
            new > 0 ? .impact(weight: .light, intensity: 0.45) : nil
        }
        .sensoryFeedback(trigger: phase) { _, new in
            new == .leaving ? .impact(weight: .medium, intensity: 0.8) : nil
        }
        .task { await play() }
    }

    // MARK: Layers

    private var introLayer: some View {
        ZStack {
            TimelineView(.animation(paused: phase == .done)) { context in
                MeshGradient(width: 3, height: 3, points: meshPoints(context.date.timeIntervalSinceReferenceDate), colors: colors)
            }

            VStack(spacing: 14) {
                letters
                Text(tagline)
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
                    .opacity(taglineVisible ? 1 : 0)
                    .offset(y: taglineVisible ? 0 : 10)
                    .blur(radius: taglineVisible ? 0 : 4)
            }
        }
    }

    private var letters: some View {
        HStack(spacing: 0) {
            ForEach(Array(wordmark.enumerated()), id: \.offset) { index, character in
                let shown = index < shownLetters
                Text(String(character))
                    .font(.system(size: 64, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .opacity(shown ? 1 : 0)
                    .blur(radius: shown ? 0 : 12)
                    .offset(y: shown ? 0 : 30)
                    .scaleEffect(shown ? 1 : 0.85, anchor: .bottom)
            }
        }
        .shadow(color: .black.opacity(0.18), radius: 16, y: 8)
        .animation(.spring(response: 0.55, dampingFraction: 0.68), value: shownLetters)
    }

    /// Corners stay pinned; edge points slide along their edge and the center
    /// orbits, so the gradient drifts without ever revealing a hard edge.
    private func meshPoints(_ t: Double) -> [SIMD2<Float>] {
        let s = Float(sin(t * 0.9)), c = Float(cos(t * 0.7)), s2 = Float(sin(t * 1.3 + 1))
        return [
            [0, 0], [0.5 + 0.2 * s, 0], [1, 0],
            [0, 0.5 + 0.15 * c], [0.5 + 0.18 * c, 0.5 + 0.16 * s2], [1, 0.5 - 0.15 * s],
            [0, 1], [0.5 - 0.2 * c, 1], [1, 1],
        ]
    }

    // MARK: Sequence

    private func play() async {
        guard !started else { return }
        started = true
        if reduceMotion {
            shownLetters = wordmark.count
            taglineVisible = true
            guard await pause(1.2) else { return }
            withAnimation(.easeOut(duration: 0.4)) { phase = .done }
            onFinished()
            return
        }
        guard await pause(0.3) else { return }
        for i in 1...max(wordmark.count, 1) {
            shownLetters = i
            guard await pause(0.085) else { return }
        }
        guard await pause(0.3) else { return }
        withAnimation(.easeOut(duration: 0.5)) { taglineVisible = true }
        guard await pause(1.0) else { return }
        withAnimation(.timingCurve(0.7, 0, 0.2, 1, duration: 0.85)) { phase = .leaving }
        guard await pause(0.85) else { return }
        phase = .done
        onFinished()
    }

    private func pause(_ seconds: Double) async -> Bool {
        do { try await Task.sleep(for: .seconds(seconds)) } catch { return false }
        return true
    }
}

/// Ready-made 3×3 mesh palettes for `MeshWordmarkIntro`.
public enum MeshWordmarkIntroPalette {
    /// Deep ocean into warm coral: reads well behind white type in any appearance.
    public static let ocean: [Color] = [
        Color(red: 0.04, green: 0.08, blue: 0.20), Color(red: 0.07, green: 0.22, blue: 0.40), Color(red: 0.02, green: 0.30, blue: 0.38),
        Color(red: 0.80, green: 0.33, blue: 0.30), Color(red: 0.96, green: 0.52, blue: 0.36), Color(red: 0.08, green: 0.42, blue: 0.50),
        Color(red: 0.10, green: 0.09, blue: 0.25), Color(red: 0.93, green: 0.66, blue: 0.43), Color(red: 0.05, green: 0.16, blue: 0.32),
    ]

    /// Dusk greens and gold.
    public static let grove: [Color] = [
        Color(red: 0.03, green: 0.14, blue: 0.12), Color(red: 0.06, green: 0.30, blue: 0.24), Color(red: 0.02, green: 0.20, blue: 0.22),
        Color(red: 0.16, green: 0.48, blue: 0.36), Color(red: 0.86, green: 0.74, blue: 0.42), Color(red: 0.10, green: 0.38, blue: 0.40),
        Color(red: 0.04, green: 0.12, blue: 0.16), Color(red: 0.55, green: 0.62, blue: 0.34), Color(red: 0.03, green: 0.10, blue: 0.14),
    ]

    public static let samples: [[Color]] = [ocean, grove]
}

// MARK: - Preview

#Preview("Mesh Wordmark Intro") {
    MeshWordmarkIntro(wordmark: "atlas", tagline: "Plan less. Wander more.") {
        NavigationStack {
            List {
                Section("Upcoming") {
                    Label("Lisbon · Mar 14–19", systemImage: "airplane")
                    Label("Kyoto · May 2–11", systemImage: "airplane")
                }
            }
            .navigationTitle("Trips")
        }
    }
}
