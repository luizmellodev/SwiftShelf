import SwiftUI

// MARK: - Passcode Lock
//
// A lock screen in the spirit of the system one, for apps that guard
// private data (banking, journals, notes).
//
// - Six dots fill with a springy pop as digits come in.
// - Keypad keys light up on press, with the classic letter captions.
// - A wrong code shakes the dots red, plays an error haptic and clears.
// - The right code pulls the dots together into a checkmark, the lock
//   glyph opens, and the whole screen slides up to reveal your content.
// - Face ID is simulated (no LocalAuthentication), so it works in previews.
//
// State lives in an `@Observable` model so a host (or demo) can type,
// lock again, or swap the expected code.

// MARK: - Model

@MainActor
@Observable
public final class PasscodeLockModel {
    public enum Phase: Equatable, Sendable { case entering, wrong, verified, unlocked, scanning }

    public var correctCode: String
    public private(set) var entered = ""
    public private(set) var phase: Phase = .entering
    /// Bumped on every wrong attempt; drives the shake and error haptic.
    public private(set) var failures = 0
    public private(set) var attempts = 0
    /// Briefly set when a key is pressed programmatically, so it lights up too.
    public private(set) var flashedKey: String?
    public var onUnlock: @MainActor () -> Void = {}

    public var length: Int { correctCode.count }

    public init(correctCode: String = "123456") {
        self.correctCode = correctCode
    }

    /// Realistic sample codes for previews.
    public static let samples = ["123456", "246810", "908172"]

    public func press(_ digit: String) {
        guard phase == .entering, entered.count < length else { return }
        flash(digit)
        entered.append(digit)
        if entered.count == length { verify() }
    }

    public func deleteLast() {
        guard phase == .entering, !entered.isEmpty else { return }
        flash("delete")
        entered.removeLast()
    }

    /// A pretend biometric scan: pulse the glyph, then fill the dots and unlock.
    public func scanFaceID() {
        guard phase == .entering else { return }
        phase = .scanning
        entered = ""
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.9))
            guard phase == .scanning else { return }
            phase = .entering
            for ch in correctCode {
                entered.append(ch)
                try? await Task.sleep(for: .seconds(0.04))
            }
            verify()
        }
    }

    public func lock() {
        entered = ""
        phase = .entering
    }

    private func flash(_ key: String) {
        flashedKey = key
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.14))
            if flashedKey == key { flashedKey = nil }
        }
    }

    private func verify() {
        Task { @MainActor in
            // Let the last dot visibly fill before judging.
            try? await Task.sleep(for: .seconds(0.18))
            attempts += 1
            if entered == correctCode {
                phase = .verified
                try? await Task.sleep(for: .seconds(0.65))
                guard phase == .verified else { return }
                phase = .unlocked
                onUnlock()
            } else {
                phase = .wrong
                failures += 1
                try? await Task.sleep(for: .seconds(0.55))
                entered = ""
                phase = .entering
            }
        }
    }
}

// MARK: - View

public struct PasscodeLock<Content: View>: View {
    @State private var model: PasscodeLockModel
    var appName: String
    var appSymbol: String
    var tint: Color
    var biometrics: Bool
    var onUnlock: () -> Void
    let content: Content

    private let keys: [(String, String)] = [
        ("1", ""), ("2", "ABC"), ("3", "DEF"),
        ("4", "GHI"), ("5", "JKL"), ("6", "MNO"),
        ("7", "PQRS"), ("8", "TUV"), ("9", "WXYZ"),
    ]

    /// - Parameters:
    ///   - model: pass your own to type, lock or change the code from outside.
    ///   - content: what's revealed underneath once unlocked.
    public init(
        model: PasscodeLockModel? = nil,
        appName: String = "Ledger",
        appSymbol: String = "lock.fill",
        tint: Color = Color(red: 0.16, green: 0.62, blue: 0.56),
        biometrics: Bool = true,
        onUnlock: @escaping () -> Void = {},
        @ViewBuilder content: () -> Content
    ) {
        _model = State(initialValue: model ?? PasscodeLockModel())
        self.appName = appName
        self.appSymbol = appSymbol
        self.tint = tint
        self.biometrics = biometrics
        self.onUnlock = onUnlock
        self.content = content()
    }

    private var unlocked: Bool { model.phase == .unlocked }

    public var body: some View {
        GeometryReader { proxy in
            ZStack {
                content
                    .scaleEffect(unlocked ? 1 : 0.94)
                    .opacity(unlocked ? 1 : 0)
                    .allowsHitTesting(unlocked)

                lockScreen
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .offset(y: unlocked ? -proxy.size.height - proxy.safeAreaInsets.top - 40 : 0)
                    .allowsHitTesting(!unlocked)
            }
        }
        .animation(.spring(response: 0.6, dampingFraction: 0.86), value: unlocked)
        .sensoryFeedback(.error, trigger: model.failures)
        .sensoryFeedback(trigger: model.phase) { _, new in new == .verified ? .success : nil }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: model.entered) { old, new in new.count > old.count }
        .onAppear { model.onUnlock = { onUnlock() } }
    }

    // MARK: Lock screen

    private var lockScreen: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)
            glyph
            Text(model.phase == .wrong ? "Wrong passcode" : "Enter \(appName) Passcode")
                .font(.system(size: 19, weight: .semibold, design: .rounded))
                .foregroundStyle(model.phase == .wrong ? Color.red : Color.primary)
                .contentTransition(.interpolate)
                .padding(.top, 18)
                .animation(.easeInOut(duration: 0.25), value: model.phase)
            dots
                .padding(.top, 22)
                .frame(height: 44)
            Spacer(minLength: 24)
            keypad
            Spacer(minLength: 28)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { PasscodeLockBackdrop(tint: tint).ignoresSafeArea() }
    }

    private var glyph: some View {
        let open = model.phase == .verified || model.phase == .unlocked
        return RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(LinearGradient(colors: [tint, tint.opacity(0.65)], startPoint: .top, endPoint: .bottom))
            .frame(width: 68, height: 68)
            .overlay {
                Image(systemName: model.phase == .scanning ? "faceid" : (open ? "lock.open.fill" : appSymbol))
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.pulse, options: .repeat(.continuous), isActive: model.phase == .scanning)
            }
            .shadow(color: tint.opacity(0.4), radius: 16, y: 8)
            .scaleEffect(open ? 1.08 : 1)
            .animation(.spring(response: 0.4, dampingFraction: 0.6), value: open)
            .accessibilityHidden(true)
    }

    // MARK: Dots

    /// When verified, every dot slides to the center and fades while a
    /// checkmark grows out of the same spot.
    private var dots: some View {
        let spacing: CGFloat = 20
        let size: CGFloat = 14
        let verified = model.phase == .verified || model.phase == .unlocked
        let wrong = model.phase == .wrong
        return ZStack {
            HStack(spacing: spacing) {
                ForEach(0..<model.length, id: \.self) { i in
                    let filled = i < model.entered.count
                    let center = (CGFloat(i) - CGFloat(model.length - 1) / 2) * (size + spacing)
                    Circle()
                        .fill(wrong ? Color.red : (filled ? Color.primary : Color.clear))
                        .overlay(Circle().strokeBorder(wrong ? Color.red : Color.primary.opacity(0.55), lineWidth: 1.5))
                        .frame(width: size, height: size)
                        .scaleEffect(filled ? 1.0 : 0.82)
                        .offset(x: verified ? -center : 0)
                        .opacity(verified ? 0 : 1)
                        .animation(.spring(response: 0.28, dampingFraction: 0.5), value: filled)
                }
            }
            .keyframeAnimator(initialValue: CGFloat(0), trigger: model.failures) { content, x in
                content.offset(x: x)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(-18, duration: 0.06)
                    LinearKeyframe(16, duration: 0.08)
                    LinearKeyframe(-12, duration: 0.08)
                    LinearKeyframe(8, duration: 0.08)
                    SpringKeyframe(0, duration: 0.3, spring: .bouncy)
                }
            }

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 40, weight: .semibold))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, tint)
                .scaleEffect(verified ? 1 : 0.2)
                .opacity(verified ? 1 : 0)
                .symbolEffect(.bounce, value: verified)
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.7), value: verified)
        .animation(.easeOut(duration: 0.15), value: wrong)
        .accessibilityElement()
        .accessibilityLabel("Passcode")
        .accessibilityValue(verified ? "Unlocked" : "\(model.entered.count) of \(model.length) digits entered")
    }

    // MARK: Keypad

    private var keypad: some View {
        VStack(spacing: 16) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: 24) {
                    ForEach(0..<3, id: \.self) { col in
                        let key = keys[row * 3 + col]
                        digitKey(key.0, letters: key.1)
                    }
                }
            }
            HStack(spacing: 24) {
                Button { model.scanFaceID() } label: {
                    Image(systemName: "faceid")
                        .font(.system(size: 30, weight: .regular))
                        .frame(width: 78, height: 78)
                        .contentShape(Circle())
                }
                .buttonStyle(PasscodeLockKeyStyle(flashed: false, filled: false))
                .opacity(biometrics ? 1 : 0)
                .disabled(!biometrics)
                .accessibilityLabel("Unlock with Face ID")

                digitKey("0", letters: "")

                Button { model.deleteLast() } label: {
                    Image(systemName: "delete.left")
                        .font(.system(size: 24, weight: .regular))
                        .frame(width: 78, height: 78)
                        .contentShape(Circle())
                }
                .buttonStyle(PasscodeLockKeyStyle(flashed: model.flashedKey == "delete", filled: false))
                .opacity(model.entered.isEmpty ? 0 : 1)
                .animation(.easeOut(duration: 0.2), value: model.entered.isEmpty)
                .accessibilityLabel("Delete")
            }
        }
        .foregroundStyle(.primary)
    }

    private func digitKey(_ digit: String, letters: String) -> some View {
        Button { model.press(digit) } label: {
            VStack(spacing: -1) {
                Text(digit)
                    .font(.system(size: 34, weight: .regular, design: .rounded))
                Text(letters)
                    .font(.system(size: 10, weight: .bold))
                    .kerning(1.6)
                    .opacity(letters.isEmpty ? 0 : 0.7)
            }
            .frame(width: 78, height: 78)
            .contentShape(Circle())
        }
        .buttonStyle(PasscodeLockKeyStyle(flashed: model.flashedKey == digit, filled: true))
        .accessibilityLabel(digit)
    }
}

extension PasscodeLock where Content == EmptyView {
    /// A lock screen with nothing underneath (handle `onUnlock` yourself).
    public init(model: PasscodeLockModel? = nil, appName: String = "Ledger", onUnlock: @escaping () -> Void = {}) {
        self.init(model: model, appName: appName, onUnlock: onUnlock) { EmptyView() }
    }
}

// MARK: - Pieces

/// Translucent key circle that brightens while pressed (or when flashed by
/// a programmatic press), with a quick spring on release.
struct PasscodeLockKeyStyle: ButtonStyle {
    var flashed: Bool
    var filled: Bool

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed || flashed
        configuration.label
            .background {
                Circle()
                    .fill(Color.primary.opacity(filled ? (down ? 0.28 : 0.08) : (down ? 0.12 : 0)))
            }
            .scaleEffect(down ? 0.94 : 1)
            .animation(down ? .easeOut(duration: 0.06) : .spring(response: 0.35, dampingFraction: 0.7), value: down)
    }
}

/// Soft, slowly drifting mesh wallpaper tuned for light and dark mode.
struct PasscodeLockBackdrop: View {
    var tint: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            let t = Float(context.date.timeIntervalSinceReferenceDate)
            let dx = 0.08 * sin(t * 0.5)
            let dy = 0.06 * cos(t * 0.4)
            let base: Color = scheme == .dark ? Color(white: 0.06) : Color(white: 0.97)
            let mid: Color = tint.opacity(scheme == .dark ? 0.45 : 0.22)
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [0.5 + dx, 0.45 + dy], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ],
                colors: [
                    mid, base, base,
                    base, mid, base,
                    base, base, mid,
                ]
            )
            .background(base)
        }
    }
}

// MARK: - Preview

#Preview("Passcode Lock") {
    PasscodeLock(appName: "Ledger") {
        VStack(spacing: 8) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.largeTitle)
            Text("Balance $12,480.32").font(.title2.bold())
            Text("Try 123456").foregroundStyle(.secondary)
        }
    }
}
