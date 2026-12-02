import SwiftUI

// MARK: - Particle Assemble Splash

/// A launch splash where a field of glowing particles swirls in from the edges,
/// settles into your app's symbol, holds for a breath, then bursts outward
/// while the app fades up underneath.
///
/// Target points are sampled from the SF Symbol itself (rendered once with
/// `ImageRenderer`, then read pixel by pixel), so any filled symbol works.
/// Every frame is drawn by one `Canvas` inside a `TimelineView`: positions are a
/// pure function of time, so there is no per-particle state to animate.
public struct ParticleAssembleSplash<Content: View>: View {
    let systemImage: String
    let appName: String?
    var colors: [Color]
    var background: Color
    var particleCount: Int
    var symbolSize: CGFloat
    var holdDuration: Double
    var onFinished: () -> Void
    let content: Content

    private enum Phase: Equatable { case waiting, assembling, holding, bursting, done }

    @State private var phase: Phase = .waiting
    @State private var particles: [ParticleAssembleSplashParticle] = []
    @State private var start: Date = .now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Timeline (seconds from start).
    private let assembleTime = 1.5
    private let maxDelay = 0.4
    private let burstTime = 0.85
    private var burstStart: Double { assembleTime + holdDuration }

    public init(
        systemImage: String = "leaf.fill",
        appName: String? = nil,
        colors: [Color] = [
            Color(red: 0.55, green: 0.96, blue: 0.78),
            Color(red: 0.36, green: 0.82, blue: 0.95),
            Color(red: 0.95, green: 0.98, blue: 0.96),
        ],
        background: Color = Color(red: 0.03, green: 0.05, blue: 0.07),
        particleCount: Int = 900,
        symbolSize: CGFloat = 170,
        holdDuration: Double = 0.55,
        onFinished: @escaping () -> Void = {},
        @ViewBuilder content: () -> Content
    ) {
        self.systemImage = systemImage
        self.appName = appName
        self.colors = colors.isEmpty ? [.white] : colors
        self.background = background
        self.particleCount = max(particleCount, 50)
        self.symbolSize = symbolSize
        self.holdDuration = holdDuration
        self.onFinished = onFinished
        self.content = content()
    }

    private var revealed: Bool { phase == .bursting || phase == .done }

    public var body: some View {
        ZStack {
            content
                .opacity(revealed ? 1 : 0)
                .scaleEffect(revealed ? 1 : 1.06)
                .blur(radius: revealed ? 0 : 12)
                .allowsHitTesting(phase == .done)
                .accessibilityHidden(phase != .done)

            if phase != .done {
                ZStack {
                    background
                        .ignoresSafeArea()
                        .opacity(revealed ? 0 : 1)

                    TimelineView(.animation(paused: phase == .waiting)) { context in
                        Canvas { gc, size in
                            draw(in: &gc, size: size, t: context.date.timeIntervalSince(start))
                        }
                    }
                    .ignoresSafeArea()

                    if let appName {
                        Text(appName)
                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                            .tracking(6)
                            .textCase(.uppercase)
                            .foregroundStyle(.white.opacity(0.9))
                            .offset(y: symbolSize * 0.5 + 44)
                            .opacity(phase == .holding ? 1 : 0)
                            .blur(radius: phase == .holding ? 0 : 6)
                            .animation(.smooth(duration: 0.45), value: phase)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(appName ?? "App") is loading")
            }
        }
        .sensoryFeedback(trigger: phase) { _, new in
            switch new {
            case .holding: .impact(weight: .medium, intensity: 0.7)
            case .bursting: .impact(flexibility: .soft, intensity: 1)
            default: nil
            }
        }
        .task { await play() }
    }

    // MARK: Drawing

    private func draw(in gc: inout GraphicsContext, size: CGSize, t: Double) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let reach = max(size.width, size.height)

        // Soft halo that blooms while the symbol holds.
        let halo = haloStrength(t)
        if halo > 0.01 {
            let r = symbolSize * 0.95
            gc.fill(
                Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                with: .radialGradient(
                    Gradient(colors: [colors[0].opacity(0.28 * halo), .clear]),
                    center: center, startRadius: 0, endRadius: r
                )
            )
        }

        gc.blendMode = .plusLighter
        for p in particles {
            let target = CGPoint(x: center.x + p.target.x * symbolSize, y: center.y + p.target.y * symbolSize)
            var point: CGPoint
            var alpha: Double
            var radius = p.size

            if t < burstStart {
                let progress = min(max((t - p.delay) / (assembleTime - maxDelay), 0), 1)
                let eased = 1 - pow(1 - progress, 3)
                // Start scattered on a ring, swirling toward the target as it eases in.
                let swirl = (1 - eased) * 1.3
                let angle = p.startAngle + swirl
                let startR = p.startRadius * reach
                let from = CGPoint(x: center.x + cos(angle) * startR, y: center.y + sin(angle) * startR)
                point = CGPoint(x: from.x + (target.x - from.x) * eased, y: from.y + (target.y - from.y) * eased)
                // Once settled, a faint shimmer keeps the shape alive.
                let jitter = eased * 0.7
                point.x += sin(t * 3.1 + p.seed) * jitter
                point.y += cos(t * 2.7 + p.seed) * jitter
                alpha = 0.3 + 0.7 * eased
            } else {
                let q = min((t - burstStart) / burstTime, 1)
                let travel = (q * q * 0.9 + q * 0.35) * reach * p.burstSpeed
                point = CGPoint(x: target.x + cos(p.burstAngle) * travel, y: target.y + sin(p.burstAngle) * travel)
                alpha = 1 - q
                radius *= 1 + q * 0.8
            }

            let rect = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
            gc.fill(Path(ellipseIn: rect), with: .color(colors[p.colorIndex % colors.count].opacity(alpha)))
        }
    }

    private func haloStrength(_ t: Double) -> Double {
        if t < assembleTime - 0.3 { return 0 }
        if t < burstStart { return min((t - (assembleTime - 0.3)) / 0.5, 1) }
        return max(1 - (t - burstStart) / 0.3, 0)
    }

    // MARK: Sequence

    private func play() async {
        guard phase == .waiting else { return }
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.4)) { phase = .done }
            onFinished()
            return
        }
        particles = ParticleAssembleSplashParticle.make(
            points: ParticleAssembleSplashSampler.points(systemImage: systemImage, count: particleCount),
            colorCount: colors.count,
            maxDelay: maxDelay
        )
        start = .now
        phase = .assembling
        guard await pause(assembleTime) else { return }
        phase = .holding
        guard await pause(holdDuration) else { return }
        withAnimation(.smooth(duration: 0.75)) { phase = .bursting }
        guard await pause(burstTime) else { return }
        phase = .done
        onFinished()
    }

    private func pause(_ seconds: Double) async -> Bool {
        do { try await Task.sleep(for: .seconds(seconds)) } catch { return false }
        return true
    }
}

// MARK: - Particle

/// Everything a particle needs is fixed up front; its position is derived from time.
struct ParticleAssembleSplashParticle {
    /// Point inside the symbol, in unit space centered on 0 (-0.5...0.5).
    let target: CGPoint
    let startAngle: Double
    /// Fraction of the screen's longer side.
    let startRadius: Double
    let delay: Double
    let size: CGFloat
    let colorIndex: Int
    let burstAngle: Double
    let burstSpeed: Double
    let seed: Double

    static func make(points: [CGPoint], colorCount: Int, maxDelay: Double) -> [ParticleAssembleSplashParticle] {
        var rng = ParticleAssembleSplashRNG(seed: 42)
        return points.map { point in
            // Burst away from the symbol's center, with some spread.
            let outward = atan2(point.y, point.x)
            return ParticleAssembleSplashParticle(
                target: point,
                startAngle: Double.random(in: 0..<(2 * .pi), using: &rng),
                startRadius: Double.random(in: 0.25...0.75, using: &rng),
                delay: Double.random(in: 0...maxDelay, using: &rng),
                size: CGFloat.random(in: 0.9...2.1, using: &rng),
                colorIndex: Int.random(in: 0..<max(colorCount, 1), using: &rng),
                burstAngle: outward + Double.random(in: -0.6...0.6, using: &rng),
                burstSpeed: Double.random(in: 0.35...1.0, using: &rng),
                seed: Double.random(in: 0..<100, using: &rng)
            )
        }
    }
}

// MARK: - Sampler

/// Rasterizes an SF Symbol once and returns points from its filled pixels.
enum ParticleAssembleSplashSampler {
    @MainActor
    static func points(systemImage: String, count: Int) -> [CGPoint] {
        let side: CGFloat = 120
        let renderer = ImageRenderer(
            content: Image(systemName: systemImage)
                .font(.system(size: side * 0.78, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: side, height: side)
        )
        renderer.scale = 1

        var filled: [CGPoint] = []
        if let image = renderer.cgImage {
            let w = image.width, h = image.height
            var pixels = [UInt8](repeating: 0, count: w * h * 4)
            pixels.withUnsafeMutableBytes { buffer in
                guard let ctx = CGContext(
                    data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return }
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
            for y in 0..<h {
                for x in 0..<w where pixels[(y * w + x) * 4 + 3] > 140 {
                    filled.append(CGPoint(x: (CGFloat(x) + 0.5) / CGFloat(w) - 0.5, y: (CGFloat(y) + 0.5) / CGFloat(h) - 0.5))
                }
            }
        }
        if filled.count < 20 { filled = heart(count: count) }

        var rng = ParticleAssembleSplashRNG(seed: 7)
        filled.shuffle(using: &rng)
        let jitter = 0.5 / side
        return (0..<count).map { i in
            let p = filled[i % filled.count]
            return CGPoint(
                x: p.x + CGFloat.random(in: -jitter...jitter, using: &rng),
                y: p.y + CGFloat.random(in: -jitter...jitter, using: &rng)
            )
        }
    }

    /// Fallback shape when the symbol can't be rendered.
    private static func heart(count: Int) -> [CGPoint] {
        (0..<count).map { i in
            let t = Double(i) / Double(count) * 2 * .pi
            let fill = Double((i * 7919) % 100) / 100 // spread points inward
            let x = 16 * pow(sin(t), 3)
            let y = -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))
            return CGPoint(x: x / 36 * fill, y: y / 36 * fill)
        }
    }
}

/// Small deterministic generator so the formation looks the same on every launch.
struct ParticleAssembleSplashRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

// MARK: - Preview

#Preview("Particle Assemble Splash") {
    ParticleAssembleSplash(systemImage: "leaf.fill", appName: "Grove") {
        NavigationStack {
            List {
                Section("Today") {
                    Label("Water the monstera", systemImage: "drop.fill")
                    Label("Repot the fiddle leaf", systemImage: "leaf")
                    Label("Rotate the succulents", systemImage: "sun.max")
                }
            }
            .navigationTitle("Grove")
        }
    }
}
