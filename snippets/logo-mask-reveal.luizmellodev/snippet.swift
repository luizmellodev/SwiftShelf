import SwiftUI

// MARK: - Logo Mask Reveal

/// A launch splash that hands off to your app with the classic "logo window" reveal.
///
/// On a brand-colored screen the logo tile springs in and its symbol draws on.
/// After a short beat the tile dips (anticipation), then scales up as a `.mask`
/// over your content: the app shows through the growing tile until its rounded
/// corners pass the screen edges. Touches reach the content only once it is fully
/// revealed. Plays once per view identity; give it a new `.id` to replay.
public struct LogoMaskReveal<Content: View>: View {
    let systemImage: String
    let appName: String
    var brandColor: Color
    var logoColor: Color
    var logoSize: CGFloat
    var holdDuration: Double
    var onFinished: () -> Void
    let content: Content

    private enum Phase: Equatable { case hidden, logo, anticipate, expanding, done }

    @State private var phase: Phase = .hidden
    @State private var symbolVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        systemImage: String = "book.closed.fill",
        appName: String = "App",
        brandColor: Color = Color(red: 0.12, green: 0.42, blue: 0.95),
        logoColor: Color = .white,
        logoSize: CGFloat = 112,
        holdDuration: Double = 0.55,
        onFinished: @escaping () -> Void = {},
        @ViewBuilder content: () -> Content
    ) {
        self.systemImage = systemImage
        self.appName = appName
        self.brandColor = brandColor
        self.logoColor = logoColor
        self.logoSize = logoSize
        self.holdDuration = holdDuration
        self.onFinished = onFinished
        self.content = content()
    }

    public var body: some View {
        GeometryReader { proxy in
            let cover = coverScale(size: proxy.size, insets: proxy.safeAreaInsets)
            ZStack {
                if phase != .done {
                    brandColor
                        .ignoresSafeArea()
                        .transition(.identity)
                }

                content
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    // Starts slightly zoomed and settles as the window opens: gives the reveal depth.
                    .scaleEffect(phase == .expanding || phase == .done ? 1 : 1.12)
                    .mask {
                        RoundedRectangle(cornerRadius: logoSize * 0.225, style: .continuous)
                            .frame(width: logoSize, height: logoSize)
                            .scaleEffect(maskScale(cover: cover))
                    }
                    .allowsHitTesting(phase == .done)
                    .accessibilityHidden(phase != .done)

                if phase != .done {
                    tile
                        // Opacity runs on its own quick curve so the tile clears early in the expansion.
                        .opacity(phase == .hidden || phase == .expanding ? 0 : 1)
                        .animation(.easeOut(duration: phase == .expanding ? 0.22 : 0.3), value: phase)
                        .scaleEffect(tileScale(cover: cover))
                        .allowsHitTesting(false)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(appName) is loading")
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .sensoryFeedback(trigger: phase) { _, new in
            switch new {
            case .logo: .impact(flexibility: .soft, intensity: 0.8)
            case .expanding: .impact(weight: .light, intensity: 0.6)
            default: nil
            }
        }
        .task { await play() }
    }

    // MARK: Tile

    private var tile: some View {
        RoundedRectangle(cornerRadius: logoSize * 0.225, style: .continuous)
            .fill(logoColor)
            .frame(width: logoSize, height: logoSize)
            .overlay { symbol }
            .shadow(color: .black.opacity(0.18), radius: 24, y: 12)
    }

    @ViewBuilder private var symbol: some View {
        ZStack {
            if symbolVisible {
                let glyph = Image(systemName: systemImage)
                    .font(.system(size: logoSize * 0.46, weight: .semibold))
                    .foregroundStyle(brandColor)
                if #available(iOS 26.0, *) {
                    glyph.transition(.symbolEffect(.drawOn.byLayer))
                } else {
                    glyph.transition(.scale(scale: 0.4).combined(with: .opacity))
                }
            }
        }
    }

    // MARK: Geometry

    /// Scale at which the rounded tile's corners clear the farthest screen corner.
    /// A squircle of side `a` (radius 0.225a) reaches ~0.614a along its diagonal.
    private func coverScale(size: CGSize, insets: EdgeInsets) -> CGFloat {
        let w = size.width + insets.leading + insets.trailing
        let h = size.height + insets.top + insets.bottom
        let diagonal = sqrt(w * w + h * h)
        return (diagonal / 2 / 0.614) / logoSize * 1.15
    }

    private func tileScale(cover: CGFloat) -> CGFloat {
        switch phase {
        case .hidden: 0.3
        case .logo: 1
        case .anticipate: 0.86
        case .expanding, .done: cover
        }
    }

    private func maskScale(cover: CGFloat) -> CGFloat {
        if reduceMotion, phase == .done { return cover }
        return phase == .hidden ? 0.001 : tileScale(cover: cover)
    }

    // MARK: Sequence

    private func play() async {
        guard phase == .hidden else { return }
        if reduceMotion {
            guard await pause(0.6) else { return }
            withAnimation(.easeOut(duration: 0.35)) { phase = .done }
            onFinished()
            return
        }
        guard await pause(0.15) else { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { phase = .logo }
        guard await pause(0.12) else { return }
        withAnimation(.smooth(duration: 0.6)) { symbolVisible = true }
        guard await pause(0.6 + holdDuration) else { return }
        withAnimation(.easeInOut(duration: 0.22)) { phase = .anticipate }
        guard await pause(0.22) else { return }
        // Ease in hard, then sweep: the tile seems to rush toward the viewer.
        withAnimation(.timingCurve(0.7, 0, 0.25, 1, duration: 0.8)) { phase = .expanding }
        guard await pause(0.8) else { return }
        phase = .done
        onFinished()
    }

    private func pause(_ seconds: Double) async -> Bool {
        do { try await Task.sleep(for: .seconds(seconds)) } catch { return false }
        return true
    }
}

// MARK: - Preview

#Preview("Logo Mask Reveal") {
    LogoMaskReveal(systemImage: "book.closed.fill", appName: "Margin") {
        NavigationStack {
            List {
                Section("Continue reading") {
                    Label("The Overstory · 62%", systemImage: "book")
                    Label("Piranesi · 18%", systemImage: "book")
                }
                Section("Up next") {
                    Label("Klara and the Sun", systemImage: "bookmark")
                    Label("The Remains of the Day", systemImage: "bookmark")
                }
            }
            .navigationTitle("Library")
        }
    }
}
