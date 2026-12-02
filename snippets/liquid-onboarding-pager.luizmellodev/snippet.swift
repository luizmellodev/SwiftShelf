import SwiftUI

// MARK: - Model

/// One onboarding page. The illustration is built from SF Symbols: a hero symbol
/// on a plate, with up to three satellite symbols that fly in around it.
public struct LiquidOnboardingPage: Identifiable, Hashable {
    public let id = UUID()
    let title: String
    let subtitle: String
    let symbol: String
    let satellites: [String]
    /// Main blob color; also tints the button and page indicator.
    let tint: Color
    /// Secondary glow blended into the blob.
    let glow: Color

    public init(title: String, subtitle: String, symbol: String, satellites: [String] = [], tint: Color, glow: Color) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.satellites = Array(satellites.prefix(3))
        self.tint = tint
        self.glow = glow
    }

    public static let samples: [LiquidOnboardingPage] = [
        LiquidOnboardingPage(
            title: "Plan the week\nin minutes",
            subtitle: "Drop tasks onto days, set a time, and let Tempo build a calm, realistic schedule.",
            symbol: "calendar",
            satellites: ["checkmark.circle.fill", "clock.fill", "flag.fill"],
            tint: Color(red: 1.0, green: 0.42, blue: 0.3),
            glow: Color(red: 1.0, green: 0.74, blue: 0.32)
        ),
        LiquidOnboardingPage(
            title: "Protect\nyour focus",
            subtitle: "Focus sessions silence notifications and keep a soft timer on your Lock Screen.",
            symbol: "timer",
            satellites: ["moon.fill", "bell.slash.fill", "headphones"],
            tint: Color(red: 0.08, green: 0.62, blue: 0.66),
            glow: Color(red: 0.32, green: 0.85, blue: 0.58)
        ),
        LiquidOnboardingPage(
            title: "See how far\nyou've come",
            subtitle: "Weekly reviews show streaks, finished work and where your hours really went.",
            symbol: "chart.bar.fill",
            satellites: ["flame.fill", "star.fill", "arrow.up.right"],
            tint: Color(red: 0.24, green: 0.44, blue: 1.0),
            glow: Color(red: 0.45, green: 0.78, blue: 1.0)
        ),
        LiquidOnboardingPage(
            title: "Everywhere\nyou work",
            subtitle: "Your plans sync instantly across iPhone, Mac and Apple Watch with iCloud.",
            symbol: "icloud.fill",
            satellites: ["iphone", "laptopcomputer", "applewatch"],
            tint: Color(red: 0.93, green: 0.3, blue: 0.52),
            glow: Color(red: 1.0, green: 0.6, blue: 0.42)
        ),
    ]
}

// MARK: - Pager

/// A paging onboarding where everything is driven by continuous scroll progress
/// (0…pageCount-1), not by page index: the background blob morphs its shape and
/// blends its colors in proportion to your finger, the gooey page indicator slides
/// with it, and the button morphs into "Get started" once you pass halfway to the
/// last page. Each illustration assembles with staggered springs when its page settles.
public struct LiquidOnboardingPager: View {
    let pages: [LiquidOnboardingPage]
    var finishTitle: String
    let onFinish: () -> Void
    private var externalPage: Binding<Int>?

    @State private var scrolledID: Int?
    /// Fractional page position read from the scroll offset.
    @State private var progress: CGFloat = 0
    /// The page the scroll view has come to rest on.
    @State private var settled = 0
    @State private var finishTick = 0

    public init(
        pages: [LiquidOnboardingPage] = LiquidOnboardingPage.samples,
        finishTitle: String = "Get started",
        onFinish: @escaping () -> Void = {}
    ) {
        self.pages = pages
        self.finishTitle = finishTitle
        self.onFinish = onFinish
        self.externalPage = nil
    }

    /// Drive or observe the current page from outside (for example to auto-advance).
    public init(
        pages: [LiquidOnboardingPage] = LiquidOnboardingPage.samples,
        currentPage: Binding<Int>,
        finishTitle: String = "Get started",
        onFinish: @escaping () -> Void = {}
    ) {
        self.pages = pages
        self.finishTitle = finishTitle
        self.onFinish = onFinish
        self.externalPage = currentPage
    }

    private var lastIndex: Int { max(pages.count - 1, 0) }
    private var clampedProgress: CGFloat { min(max(progress, 0), CGFloat(lastIndex)) }
    private var isLast: Bool { Int(clampedProgress.rounded()) == lastIndex }
    private var tint: Color { LiquidOnboardingMath.blend(pages, at: clampedProgress, \.tint) }

    public var body: some View {
        ZStack {
            LiquidOnboardingBackdrop(pages: pages, progress: clampedProgress)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                skipBar
                pager
                LiquidOnboardingIndicator(count: pages.count, progress: clampedProgress, tint: tint)
                    .padding(.bottom, 28)
                actionButton
                    .padding(.bottom, 16)
            }
        }
        .sensoryFeedback(.selection, trigger: settled)
        .sensoryFeedback(.success, trigger: finishTick)
        .onAppear { scrolledID = externalPage?.wrappedValue ?? 0 }
        .onChange(of: externalPage?.wrappedValue) { _, new in
            guard let new, new != settled, pages.indices.contains(new) else { return }
            withAnimation(.smooth(duration: 0.7)) { scrolledID = new }
        }
    }

    // MARK: Sections

    private var skipBar: some View {
        HStack {
            Spacer()
            Button("Skip") {
                withAnimation(.smooth(duration: 0.8)) { scrolledID = lastIndex }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .opacity(isLast ? 0 : 1)
            .disabled(isLast)
            .animation(.smooth(duration: 0.25), value: isLast)
        }
        .padding(.horizontal, 24)
        .frame(height: 44)
    }

    private var pager: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(pages.indices, id: \.self) { index in
                    LiquidOnboardingPageView(page: pages[index], isAssembled: settled == index)
                        .containerRelativeFrame(.horizontal)
                        .id(index)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition(id: $scrolledID)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.containerSize.width > 0 ? geo.contentOffset.x / geo.containerSize.width : 0
        } action: { _, new in
            progress = new
            settleIfNeeded()
        }
    }

    private var actionButton: some View {
        Button(action: advance) {
            ZStack {
                Text(finishTitle)
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .fixedSize()
                    .opacity(isLast ? 1 : 0)
                    .blur(radius: isLast ? 0 : 6)
                    .scaleEffect(isLast ? 1 : 0.7)
                Image(systemName: "arrow.right")
                    .font(.system(size: 22, weight: .bold))
                    .opacity(isLast ? 0 : 1)
                    .blur(radius: isLast ? 6 : 0)
                    .rotationEffect(.degrees(isLast ? 90 : 0))
            }
            .foregroundStyle(.white)
            .frame(width: isLast ? 240 : 66, height: 66)
            .background(Capsule().fill(tint.gradient))
            .shadow(color: tint.opacity(0.4), radius: 16, y: 8)
        }
        .buttonStyle(LiquidOnboardingPressStyle())
        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: isLast)
        .accessibilityLabel(isLast ? finishTitle : "Next page")
    }

    // MARK: Logic

    /// A page counts as settled once the offset is within 2% of it.
    private func settleIfNeeded() {
        let nearest = clampedProgress.rounded()
        guard abs(clampedProgress - nearest) < 0.02 else { return }
        let page = Int(nearest)
        guard page != settled else { return }
        settled = page
        if let externalPage, externalPage.wrappedValue != page { externalPage.wrappedValue = page }
    }

    private func advance() {
        if settled < lastIndex {
            withAnimation(.smooth(duration: 0.6)) { scrolledID = settled + 1 }
        } else {
            finishTick += 1
            onFinish()
        }
    }
}

// MARK: - Page

private struct LiquidOnboardingPageView: View {
    let page: LiquidOnboardingPage
    let isAssembled: Bool

    var body: some View {
        VStack(spacing: 32) {
            Spacer(minLength: 0)
            LiquidOnboardingIllustration(page: page, isAssembled: isAssembled)
                .frame(height: 280)
                .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                    content
                        .offset(x: phase.value * -70)
                        .scaleEffect(1 - abs(phase.value) * 0.18)
                }
            VStack(spacing: 12) {
                Text(page.title)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                Text(page.subtitle)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 36)
            .offset(y: isAssembled ? 0 : 14)
            .animation(.spring(response: 0.5, dampingFraction: 0.8).delay(isAssembled ? 0.2 : 0), value: isAssembled)
            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                content.opacity(1 - abs(phase.value) * 0.8)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Hero plate + satellites. When `isAssembled` flips on, the plate pops in, the
/// ring draws, and each satellite flies in from far outside with its own delay.
private struct LiquidOnboardingIllustration: View {
    let page: LiquidOnboardingPage
    let isAssembled: Bool

    private let angles: [Double] = [-48, 202, 74]
    private let radius: CGFloat = 116

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: isAssembled ? 1 : 0)
                .stroke(page.tint.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [4, 7]))
                .frame(width: radius * 2, height: radius * 2)
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.9).delay(isAssembled ? 0.1 : 0), value: isAssembled)

            Circle()
                .fill(.background)
                .frame(width: 150, height: 150)
                .shadow(color: page.tint.opacity(0.35), radius: 24, y: 12)
                .overlay {
                    Image(systemName: page.symbol)
                        .font(.system(size: 62, weight: .semibold))
                        .foregroundStyle(page.tint.gradient)
                        .symbolEffect(.bounce, value: isAssembled)
                }
                .scaleEffect(isAssembled ? 1 : 0.7)
                .opacity(isAssembled ? 1 : 0.35)
                .animation(.spring(response: 0.5, dampingFraction: 0.62), value: isAssembled)

            ForEach(page.satellites.indices, id: \.self) { index in
                satellite(page.satellites[index], index: index)
            }
        }
    }

    private func satellite(_ symbol: String, index: Int) -> some View {
        let angle = Angle.degrees(angles[index % angles.count])
        let distance = isAssembled ? radius : radius * 2.3
        return Image(systemName: symbol)
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 54, height: 54)
            .background(Circle().fill(LinearGradient(colors: [page.glow, page.tint], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
            .shadow(color: page.tint.opacity(0.3), radius: 10, y: 6)
            .scaleEffect(isAssembled ? 1 : 0.3)
            .rotationEffect(.degrees(isAssembled ? 0 : -60))
            .opacity(isAssembled ? 1 : 0)
            .offset(x: cos(angle.radians) * distance, y: sin(angle.radians) * distance)
            .animation(
                .spring(response: 0.6, dampingFraction: 0.66).delay(isAssembled ? 0.18 + Double(index) * 0.09 : 0),
                value: isAssembled
            )
            .accessibilityHidden(true)
    }
}

// MARK: - Backdrop

/// Two blurred blobs whose outline, rotation, position and colors are all
/// functions of the scroll progress, plus a slow time wobble so they never freeze.
private struct LiquidOnboardingBackdrop: View {
    let pages: [LiquidOnboardingPage]
    let progress: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let tint = LiquidOnboardingMath.blend(pages, at: progress, \.tint)
        let glow = LiquidOnboardingMath.blend(pages, at: progress, \.glow)
        let dark = colorScheme == .dark

        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    Color(.systemBackground)

                    LiquidOnboardingBlob(progress: progress, time: time, seed: 0)
                        .fill(LinearGradient(colors: [glow, tint], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: w * 1.15, height: w * 1.15)
                        .position(x: w * (0.5 + 0.14 * sin(Double(progress) * 1.8)), y: h * 0.36)
                        .blur(radius: 34)
                        .opacity(dark ? 0.7 : 0.5)

                    LiquidOnboardingBlob(progress: progress, time: time * 1.3, seed: 3)
                        .fill(glow)
                        .frame(width: w * 0.7, height: w * 0.7)
                        .position(x: w * (0.5 - 0.3 * cos(Double(progress) * 1.4)), y: h * (0.24 + 0.06 * sin(Double(progress) * 2.2)))
                        .blur(radius: 40)
                        .opacity(dark ? 0.55 : 0.4)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A closed polar blob: r(θ) = 1 + Σ aₖ·sin(kθ + φₖ). Each page has its own
/// amplitudes and phases; between pages they're interpolated by the fractional
/// progress, and a horizontal stretch peaks halfway through the swipe.
private struct LiquidOnboardingBlob: Shape {
    var progress: CGFloat
    var time: Double
    var seed: Int

    private static let harmonics = [2, 3, 4, 5]

    private func amplitude(_ k: Int, page: Int) -> Double {
        0.035 + 0.06 * abs(sin(Double(page * 7 + k * 3 + seed) * 1.3))
    }

    private func phase(_ k: Int, page: Int) -> Double {
        Double(page) * 1.9 + Double(k) * 0.7 + Double(seed)
    }

    func path(in rect: CGRect) -> Path {
        let p = Double(max(progress, 0))
        let lower = Int(p.rounded(.down))
        let frac = p - Double(lower)
        let stretch = sin(frac * .pi)
        let rotation = p * .pi / 2.4

        let center = CGPoint(x: rect.midX, y: rect.midY)
        let base = min(rect.width, rect.height) / 2 * 0.82
        let samples = 120
        var path = Path()

        for i in 0...samples {
            let theta = Double(i) / Double(samples) * 2 * .pi
            var r = 1.0
            for k in Self.harmonics {
                let a = amplitude(k, page: lower) * (1 - frac) + amplitude(k, page: lower + 1) * frac
                let ph = phase(k, page: lower) * (1 - frac) + phase(k, page: lower + 1) * frac
                r += a * sin(Double(k) * theta + ph + time * (0.35 + Double(k) * 0.08))
            }
            // Liquid stretch along the swipe direction mid-transition.
            r += stretch * 0.12 * cos(2 * (theta - rotation))
            let point = CGPoint(
                x: center.x + CGFloat(cos(theta + rotation) * r) * base,
                y: center.y + CGFloat(sin(theta + rotation) * r) * base
            )
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Indicator

/// A gooey page indicator: static dots plus a traveling drop drawn in one layer,
/// blurred and alpha-thresholded so the drop fuses with dots as it passes them.
private struct LiquidOnboardingIndicator: View {
    let count: Int
    let progress: CGFloat
    let tint: Color

    private let spacing: CGFloat = 22
    private let dot: CGFloat = 8

    var body: some View {
        Canvas { context, size in
            context.addFilter(.alphaThreshold(min: 0.5, color: tint))
            context.addFilter(.blur(radius: 3))
            context.drawLayer { layer in
                let startX = (size.width - CGFloat(max(count - 1, 0)) * spacing) / 2
                let midY = size.height / 2
                for i in 0..<count {
                    let x = startX + CGFloat(i) * spacing
                    layer.fill(Path(ellipseIn: CGRect(x: x - dot / 2, y: midY - dot / 2, width: dot, height: dot)), with: .color(.black))
                }
                let frac = progress - progress.rounded(.down)
                let stretch = sin(frac * .pi)
                let w = 15 + stretch * 16
                let h = 15 - stretch * 3
                let x = startX + progress * spacing
                layer.fill(
                    Path(roundedRect: CGRect(x: x - w / 2, y: midY - h / 2, width: w, height: h), cornerRadius: h / 2),
                    with: .color(.black)
                )
            }
        }
        .frame(width: CGFloat(max(count - 1, 0)) * spacing + 48, height: 26)
        .accessibilityElement()
        .accessibilityLabel("Page \(Int(progress.rounded()) + 1) of \(count)")
    }
}

// MARK: - Helpers

private enum LiquidOnboardingMath {
    /// Interpolates a page color at a fractional position.
    static func blend(_ pages: [LiquidOnboardingPage], at progress: CGFloat, _ key: KeyPath<LiquidOnboardingPage, Color>) -> Color {
        guard let first = pages.first else { return .accentColor }
        let p = min(max(Double(progress), 0), Double(pages.count - 1))
        let lower = Int(p.rounded(.down))
        let upper = min(lower + 1, pages.count - 1)
        let frac = p - Double(lower)
        guard pages.indices.contains(lower) else { return first[keyPath: key] }
        return pages[lower][keyPath: key].mix(with: pages[upper][keyPath: key], by: frac)
    }
}

private struct LiquidOnboardingPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Preview

#Preview("Liquid Onboarding Pager") {
    LiquidOnboardingPager()
}
