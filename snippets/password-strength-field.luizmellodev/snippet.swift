import SwiftUI

// MARK: - Password Strength Field
//
// A password field that coaches while you type.
//
// - A show/hide eye swaps between secure and plain text, keeping focus.
// - A segmented meter grows one segment per satisfied rule and recolors
//   the whole bar as strength climbs (red, orange, yellow, green).
// - The strength label morphs Weak -> Fair -> Good -> Strong.
// - Each rule in the checklist pops to a filled checkmark the moment it's met,
//   with a selection haptic, and a success haptic when every rule passes.

// MARK: - Model

public struct PasswordStrengthRule: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let isSatisfied: @Sendable (String) -> Bool

    public init(id: String, title: String, isSatisfied: @escaping @Sendable (String) -> Bool) {
        self.id = id
        self.title = title
        self.isSatisfied = isSatisfied
    }

    /// The common four: length, number, symbol, mixed case.
    public static let samples: [PasswordStrengthRule] = [
        .init(id: "length", title: "At least 8 characters") { $0.count >= 8 },
        .init(id: "number", title: "Contains a number") { $0.contains(where: \.isNumber) },
        .init(id: "symbol", title: "Contains a symbol") { s in
            s.contains { !$0.isLetter && !$0.isNumber && !$0.isWhitespace }
        },
        .init(id: "case", title: "Upper & lowercase letters") { s in
            s.contains(where: \.isUppercase) && s.contains(where: \.isLowercase)
        },
    ]
}

public enum PasswordStrengthLevel: Int, Comparable, Sendable {
    case empty, weak, fair, good, strong

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    var title: String {
        switch self {
        case .empty: "Too short"
        case .weak: "Weak"
        case .fair: "Fair"
        case .good: "Good"
        case .strong: "Strong"
        }
    }

    var color: Color {
        switch self {
        case .empty: Color.secondary
        case .weak: Color(red: 0.95, green: 0.27, blue: 0.27)
        case .fair: Color(red: 0.98, green: 0.55, blue: 0.16)
        case .good: Color(red: 0.92, green: 0.72, blue: 0.05)
        case .strong: Color(red: 0.16, green: 0.72, blue: 0.42)
        }
    }

    var symbol: String {
        switch self {
        case .empty: "shield"
        case .weak: "shield.slash"
        case .fair, .good: "shield.lefthalf.filled"
        case .strong: "checkmark.shield.fill"
        }
    }

    /// Maps "rules met" onto four levels, whatever the number of rules.
    static func from(met: Int, of total: Int, isEmpty: Bool) -> Self {
        guard !isEmpty, total > 0 else { return .empty }
        let ratio = Double(met) / Double(total)
        switch ratio {
        case 1: return .strong
        case 0.7...: return .good
        case 0.4...: return .fair
        default: return .weak
        }
    }
}

// MARK: - View

public struct PasswordStrengthField: View {
    @Binding var text: String
    var title: String
    var placeholder: String
    var rules: [PasswordStrengthRule]
    @Binding var isRevealed: Bool

    @State private var internalRevealed = false
    @FocusState private var focus: PasswordStrengthFieldFocus?
    private let usesInternalReveal: Bool

    /// - Parameters:
    ///   - isRevealed: optionally drive the eye toggle from outside.
    public init(
        text: Binding<String>,
        title: String = "Password",
        placeholder: String = "Create a password",
        rules: [PasswordStrengthRule] = PasswordStrengthRule.samples,
        isRevealed: Binding<Bool>? = nil
    ) {
        _text = text
        self.title = title
        self.placeholder = placeholder
        self.rules = rules
        _isRevealed = isRevealed ?? .constant(false)
        usesInternalReveal = isRevealed == nil
    }

    private var focused: Bool { focus != nil }
    private var revealed: Bool { usesInternalReveal ? internalRevealed : isRevealed }
    private var metIDs: Set<String> { Set(rules.filter { $0.isSatisfied(text) }.map(\.id)) }
    private var level: PasswordStrengthLevel {
        .from(met: metIDs.count, of: rules.count, isEmpty: text.isEmpty)
    }
    /// How many of the four meter segments are lit.
    private var litSegments: Int { text.isEmpty ? 0 : max(level.rawValue, 1) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            field
            meter
            checklist
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.72), value: level)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: metIDs)
        .sensoryFeedback(trigger: metIDs.count) { old, new in
            new > old ? (new == rules.count ? .success : .selection) : nil
        }
    }

    // MARK: Field

    private var field: some View {
        HStack(spacing: 12) {
            Image(systemName: "key.horizontal")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(focused ? level.color : Color.secondary)
                .frame(width: 22)
                .accessibilityHidden(true)

            // Both fields stay in the hierarchy; focus hops between them on toggle
            // so the keyboard stays up.
            ZStack {
                SecureField(placeholder, text: $text)
                    .opacity(revealed ? 0 : 1)
                    .focused($focus, equals: .secure)
                    .allowsHitTesting(!revealed)
                TextField(placeholder, text: $text)
                    .opacity(revealed ? 1 : 0)
                    .focused($focus, equals: .plain)
                    .allowsHitTesting(revealed)
                    .monospaced()
            }
            .textContentType(.newPassword)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityLabel(title)
            .accessibilityValue("Strength \(level.title)")

            Button {
                if usesInternalReveal { internalRevealed.toggle() } else { isRevealed.toggle() }
            } label: {
                Image(systemName: revealed ? "eye.slash" : "eye")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: revealed)
            .onChange(of: revealed) { _, now in
                if focus != nil { focus = now ? .plain : .secure }
            }
            .accessibilityLabel(revealed ? "Hide password" : "Show password")
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .frame(height: 54)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.tertiarySystemFill)))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(focused ? level.color.opacity(text.isEmpty ? 0.5 : 1) : .clear, lineWidth: 1.5)
        )
        .animation(.easeOut(duration: 0.2), value: focused)
    }

    // MARK: Meter

    private var meter: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(level.color)
                                .scaleEffect(x: i < litSegments ? 1 : 0, anchor: .leading)
                                // Stagger so the fill visibly travels left to right.
                                .animation(.spring(response: 0.42, dampingFraction: 0.78).delay(Double(i) * 0.04), value: litSegments)
                        }
                        .frame(height: 6)
                }
            }

            HStack(spacing: 5) {
                Image(systemName: level.symbol)
                    .contentTransition(.symbolEffect(.replace))
                Text(level.title)
                    .contentTransition(.interpolate)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(level.color)
            .frame(minWidth: 86, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Password strength")
        .accessibilityValue(level.title)
    }

    // MARK: Checklist

    private var checklist: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(rules) { rule in
                let met = metIDs.contains(rule.id)
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .strokeBorder(Color.secondary.opacity(0.45), lineWidth: 1.5)
                            .opacity(met ? 0 : 1)
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, PasswordStrengthLevel.strong.color)
                            .scaleEffect(met ? 1 : 0.2)
                            .opacity(met ? 1 : 0)
                    }
                    .frame(width: 18, height: 18)

                    Text(rule.title)
                        .font(.subheadline)
                        .foregroundStyle(met ? Color.primary : Color.secondary)
                }
                .offset(x: met ? 2 : 0)
                .accessibilityElement(children: .combine)
                .accessibilityValue(met ? "Met" : "Not met")
            }
        }
        .padding(.top, 2)
    }
}

enum PasswordStrengthFieldFocus: Hashable { case secure, plain }

// MARK: - Preview

#Preview("Password Strength Field") {
    @Previewable @State var password = "Sunset#2"
    VStack(alignment: .leading, spacing: 24) {
        Text("Create a password").font(.title.bold())
        PasswordStrengthField(text: $password)
    }
    .padding(24)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Color(.systemBackground))
}
