import SwiftUI

// MARK: - Morphing Login / Sign Up
//
// One auth card that morphs between Log in and Sign up.
//
// - A segmented header slides its pill between the two modes.
// - Name and Confirm password fields grow in and out, while the title,
//   subtitle and button text morph glyph by glyph (`contentTransition`).
// - An invalid submit shakes the whole card, outlines the offending field,
//   shows an inline hint and plays an error haptic.
// - A valid submit squeezes the button capsule into a circle, spins, then
//   lands on a checkmark with a success haptic.
//
// State lives in an `@Observable` model so a host (or a demo script) can
// switch modes, fill fields and submit programmatically.

// MARK: - Model

public enum MorphingLoginMode: String, CaseIterable, Identifiable, Sendable {
    case logIn, signUp

    public var id: String { rawValue }

    var segmentTitle: String { self == .logIn ? "Log in" : "Sign up" }
    var title: String { self == .logIn ? "Welcome back" : "Create account" }
    var subtitle: String {
        self == .logIn ? "Log in to pick up where you left off." : "It takes less than a minute."
    }
    var buttonTitle: String { self == .logIn ? "Log in" : "Create account" }
}

public enum MorphingLoginField: Hashable, Sendable {
    case name, email, password, confirm
}

/// What the card hands to your submit handler.
public struct MorphingLoginCredentials: Equatable, Sendable {
    public var mode: MorphingLoginMode
    public var name: String
    public var email: String
    public var password: String

    /// Realistic sample accounts for previews and demos.
    public static let samples: [MorphingLoginCredentials] = [
        .init(mode: .logIn, name: "", email: "maya.chen@hey.com", password: "sunset-harbor-42"),
        .init(mode: .signUp, name: "Maya Chen", email: "maya.chen@hey.com", password: "sunset-harbor-42"),
    ]
}

@MainActor
@Observable
public final class MorphingLoginModel {
    public enum Phase: Equatable, Sendable { case idle, loading, success }

    public var mode: MorphingLoginMode
    public var name = ""
    public var email = ""
    public var password = ""
    public var confirm = ""

    public private(set) var phase: Phase = .idle
    public private(set) var invalidField: MorphingLoginField?
    public private(set) var errorMessage: String?
    /// Bumped on every failed submit; drives the shake and the error haptic.
    public private(set) var failures = 0

    /// Simulated network call by default. Return `true` to accept.
    public var authenticate: @MainActor (MorphingLoginCredentials) async -> Bool
    public var onSuccess: @MainActor (MorphingLoginCredentials) -> Void = { _ in }

    public init(
        mode: MorphingLoginMode = .logIn,
        authenticate: @escaping @MainActor (MorphingLoginCredentials) async -> Bool = { _ in
            try? await Task.sleep(for: .seconds(1.1))
            return true
        }
    ) {
        self.mode = mode
        self.authenticate = authenticate
    }

    public var credentials: MorphingLoginCredentials {
        .init(mode: mode, name: name, email: email, password: password)
    }

    public func toggleMode() {
        mode = mode == .logIn ? .signUp : .logIn
        clearError()
    }

    public func clearError(_ field: MorphingLoginField? = nil) {
        guard field == nil || field == invalidField else { return }
        invalidField = nil
        errorMessage = nil
    }

    /// Returns the first invalid field (top to bottom) and a short hint.
    public func validate() -> (field: MorphingLoginField, message: String)? {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        if mode == .signUp, trimmedName.count < 2 { return (.name, "Tell us your name.") }
        let mail = email.trimmingCharacters(in: .whitespaces)
        let parts = mail.split(separator: "@")
        if parts.count != 2 || !parts[1].contains(".") { return (.email, "That email doesn't look right.") }
        if password.count < 8 { return (.password, "Use at least 8 characters.") }
        if mode == .signUp, confirm != password { return (.confirm, "Passwords don't match.") }
        return nil
    }

    public func submit() {
        guard phase == .idle else { return }
        if let problem = validate() {
            invalidField = problem.field
            errorMessage = problem.message
            failures += 1
            return
        }
        clearError()
        phase = .loading
        let creds = credentials
        Task { @MainActor in
            let ok = await authenticate(creds)
            if ok {
                phase = .success
                onSuccess(creds)
            } else {
                phase = .idle
                invalidField = .password
                errorMessage = "Wrong email or password."
                failures += 1
            }
        }
    }

    /// Back to a clean idle card in the given mode.
    public func reset(mode: MorphingLoginMode = .logIn) {
        self.mode = mode
        name = ""; email = ""; password = ""; confirm = ""
        phase = .idle
        clearError()
    }
}

// MARK: - View

public struct MorphingLogin: View {
    @State private var model: MorphingLoginModel
    var tint: Color
    var onSuccess: (MorphingLoginCredentials) -> Void

    @FocusState private var focus: MorphingLoginField?
    @Namespace private var segment
    @State private var buttonWidth: CGFloat = 0

    private let spring = Animation.spring(response: 0.45, dampingFraction: 0.82)

    /// Pass your own model to drive the card from outside (switch modes, prefill, submit).
    public init(
        model: MorphingLoginModel? = nil,
        tint: Color = Color(red: 0.13, green: 0.44, blue: 0.96),
        onSuccess: @escaping (MorphingLoginCredentials) -> Void = { _ in }
    ) {
        _model = State(initialValue: model ?? MorphingLoginModel())
        self.tint = tint
        self.onSuccess = onSuccess
    }

    public var body: some View {
        VStack(spacing: 22) {
            header
            segmentedControl
            fields
            submitButton
            footer
        }
        .padding(24)
        .background {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: .black.opacity(0.08), radius: 24, y: 12)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        }
        // Shake: a decaying horizontal wobble each time a submit fails.
        .keyframeAnimator(initialValue: CGFloat(0), trigger: model.failures) { content, x in
            content.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(-14, duration: 0.06)
                LinearKeyframe(12, duration: 0.08)
                LinearKeyframe(-9, duration: 0.08)
                LinearKeyframe(6, duration: 0.08)
                SpringKeyframe(0, duration: 0.25, spring: .bouncy)
            }
        }
        .animation(spring, value: model.mode)
        .animation(spring, value: model.invalidField)
        .animation(.spring(response: 0.5, dampingFraction: 0.72), value: model.phase)
        .sensoryFeedback(.error, trigger: model.failures)
        .sensoryFeedback(.selection, trigger: model.mode)
        .sensoryFeedback(trigger: model.phase) { _, new in new == .success ? .success : nil }
        .onAppear { model.onSuccess = { onSuccess($0) } }
        .disabled(model.phase != .idle)
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(LinearGradient(colors: [tint, tint.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 56, height: 56)
                .overlay {
                    Image(systemName: model.mode == .logIn ? "person.fill" : "person.badge.plus")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                        .contentTransition(.symbolEffect(.replace))
                }
                .shadow(color: tint.opacity(0.35), radius: 12, y: 6)
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(model.mode.title)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .contentTransition(.interpolate)
                Text(model.mode.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .contentTransition(.interpolate)
            }
            .multilineTextAlignment(.center)
        }
    }

    // MARK: Segmented control

    private var segmentedControl: some View {
        HStack(spacing: 0) {
            ForEach(MorphingLoginMode.allCases) { mode in
                Button {
                    guard model.mode != mode else { return }
                    withAnimation(spring) { model.mode = mode; model.clearError() }
                } label: {
                    Text(mode.segmentTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(model.mode == mode ? Color.primary : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background {
                            if model.mode == mode {
                                Capsule()
                                    .fill(Color(.systemBackground))
                                    .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
                                    .matchedGeometryEffect(id: "pill", in: segment)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(model.mode == mode ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Color(.tertiarySystemFill)))
    }

    // MARK: Fields

    private var fields: some View {
        VStack(spacing: 12) {
            if model.mode == .signUp {
                fieldRow(.name, "Full name", "person", text: $model.name, secure: false)
                    .transition(MorphingLoginFieldTransition.grow)
            }
            fieldRow(.email, "Email", "envelope", text: $model.email, secure: false)
            fieldRow(.password, "Password", "lock", text: $model.password, secure: true)
            if model.mode == .signUp {
                fieldRow(.confirm, "Confirm password", "lock.rotation", text: $model.confirm, secure: true)
                    .transition(MorphingLoginFieldTransition.grow)
            }

            if let message = model.errorMessage {
                Label(message, systemImage: "exclamationmark.circle.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 4)
                    .transition(.blurReplace.combined(with: .offset(y: -6)))
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }

    private func fieldRow(
        _ field: MorphingLoginField,
        _ placeholder: String,
        _ icon: String,
        text: Binding<String>,
        secure: Bool
    ) -> some View {
        let invalid = model.invalidField == field
        let focused = focus == field
        return HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(invalid ? Color.red : (focused ? tint : Color.secondary))
                .frame(width: 22)
                .symbolEffect(.bounce, value: invalid ? model.failures : 0)
            Group {
                if secure {
                    SecureField(placeholder, text: text)
                        .textContentType(field == .password && model.mode == .logIn ? .password : .newPassword)
                } else {
                    TextField(placeholder, text: text)
                        .textContentType(field == .email ? .emailAddress : .name)
                        .keyboardType(field == .email ? .emailAddress : .default)
                        .textInputAutocapitalization(field == .email ? .never : .words)
                        .autocorrectionDisabled()
                }
            }
            .focused($focus, equals: field)
            .submitLabel(.next)
            .onSubmit { advance(from: field) }
        }
        .font(.body)
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(invalid ? Color.red.opacity(0.08) : Color(.tertiarySystemFill))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(invalid ? Color.red : (focused ? tint : .clear), lineWidth: 1.5)
        )
        .animation(.easeOut(duration: 0.18), value: focused)
        .onChange(of: text.wrappedValue) { model.clearError(field) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(placeholder)
        .accessibilityValue(invalid ? (model.errorMessage ?? "Invalid") : "")
    }

    private func advance(from field: MorphingLoginField) {
        let order: [MorphingLoginField] = model.mode == .signUp ? [.name, .email, .password, .confirm] : [.email, .password]
        if let i = order.firstIndex(of: field), i + 1 < order.count {
            focus = order[i + 1]
        } else {
            focus = nil
            model.submit()
        }
    }

    // MARK: Submit button

    /// Capsule -> spinner circle -> checkmark. The width is measured so the
    /// squeeze to a circle is a real interpolated size change.
    private var submitButton: some View {
        let collapsed = model.phase != .idle
        return Button {
            focus = nil
            model.submit()
        } label: {
            ZStack {
                switch model.phase {
                case .idle:
                    Text(model.mode.buttonTitle)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .contentTransition(.interpolate)
                        .transition(.opacity.combined(with: .scale(0.8)))
                case .loading:
                    MorphingLoginSpinner()
                        .frame(width: 24, height: 24)
                        .transition(.opacity.combined(with: .scale(0.5)))
                case .success:
                    Image(systemName: "checkmark")
                        .font(.system(size: 22, weight: .heavy))
                        .transition(.scale(0.3).combined(with: .opacity))
                        .symbolEffect(.bounce, value: model.phase)
                }
            }
            .foregroundStyle(.white)
            .frame(width: collapsed ? 56 : max(buttonWidth, 56), height: 56)
            .background {
                Capsule()
                    .fill(model.phase == .success ? Color.green : tint)
                    .shadow(color: (model.phase == .success ? Color.green : tint).opacity(0.35), radius: 14, y: 8)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(MorphingLoginPressStyle())
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { buttonWidth = $0 }
        .accessibilityLabel(accessibilityButtonLabel)
    }

    private var accessibilityButtonLabel: String {
        switch model.phase {
        case .idle: model.mode.buttonTitle
        case .loading: "Signing in"
        case .success: "Signed in"
        }
    }

    // MARK: Footer

    private var footer: some View {
        Group {
            if model.mode == .logIn {
                Button("Forgot password?") {}
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(tint)
                    .transition(.blurReplace)
            } else {
                Text("By continuing you agree to the Terms and Privacy Policy.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .transition(.blurReplace)
            }
        }
        .frame(minHeight: 34)
    }
}

// MARK: - Pieces

/// Fields grow from the top edge while fading, so the card height flows.
enum MorphingLoginFieldTransition {
    static var grow: AnyTransition {
        .asymmetric(
            insertion: .scale(scale: 0.9, anchor: .top).combined(with: .opacity).combined(with: .offset(y: -10)),
            removal: .scale(scale: 0.9, anchor: .top).combined(with: .opacity)
        )
    }
}

struct MorphingLoginPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// A trimmed ring that spins forever while it's on screen.
struct MorphingLoginSpinner: View {
    @State private var spinning = false

    var body: some View {
        Circle()
            .trim(from: 0.1, to: 0.8)
            .stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .rotationEffect(.degrees(spinning ? 360 : 0))
            .animation(.linear(duration: 0.8).repeatForever(autoreverses: false), value: spinning)
            .onAppear { spinning = true }
    }
}

// MARK: - Preview

#Preview("Morphing Login") {
    ScrollView {
        MorphingLogin(model: {
            let m = MorphingLoginModel()
            m.email = MorphingLoginCredentials.samples[0].email
            return m
        }())
        .padding(20)
        .padding(.top, 40)
    }
    .background(Color(.systemGroupedBackground))
}
