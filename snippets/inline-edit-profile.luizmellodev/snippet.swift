import SwiftUI

// MARK: - Model

public struct InlineEditProfileFields: Equatable {
    public var name: String
    public var username: String
    public var bio: String
    public var location: String

    public init(name: String, username: String, bio: String, location: String) {
        self.name = name
        self.username = username
        self.bio = bio
        self.location = location
    }

    public static let samples: [InlineEditProfileFields] = [
        InlineEditProfileFields(
            name: "Maya Okafor",
            username: "mayaokafor",
            bio: "Product designer. Film photography and slow runs.",
            location: "San Francisco, CA"
        ),
        InlineEditProfileFields(
            name: "Daniel Reyes",
            username: "dreyes",
            bio: "iOS engineer. Writes about SwiftUI on weekends.",
            location: "Austin, TX"
        ),
    ]
}

public enum InlineEditProfileField: String, CaseIterable, Identifiable {
    case name, username, bio, location

    public var id: String { rawValue }

    var title: String {
        switch self {
        case .name: "Name"
        case .username: "Username"
        case .bio: "Bio"
        case .location: "Location"
        }
    }

    var symbol: String {
        switch self {
        case .name: "person"
        case .username: "at"
        case .bio: "text.quote"
        case .location: "mappin.and.ellipse"
        }
    }

    var keyPath: WritableKeyPath<InlineEditProfileFields, String> {
        switch self {
        case .name: \.name
        case .username: \.username
        case .bio: \.bio
        case .location: \.location
        }
    }
}

/// Holds the saved profile, the draft being edited and the edit state. Drive
/// it from code (`edit()`, change `draft`, `save()`) to script a demo, or let
/// the user do it through the view.
@MainActor @Observable
public final class InlineEditProfileModel {
    public var profile: InlineEditProfileFields
    public var draft: InlineEditProfileFields
    public var isEditing = false
    /// The highlighted field. Follows keyboard focus; can also be set from code.
    public var activeField: InlineEditProfileField?
    /// Fields that changed in the last save, for the confirmation pulse.
    public var savedFields: Set<InlineEditProfileField> = []
    /// Increments on every save; the view keys its confirmation off it.
    public private(set) var saveCount = 0

    public init(profile: InlineEditProfileFields = InlineEditProfileFields.samples[0]) {
        self.profile = profile
        self.draft = profile
    }

    public var canSave: Bool {
        !draft.name.trimmingCharacters(in: .whitespaces).isEmpty && !draft.username.trimmingCharacters(in: .whitespaces).isEmpty
    }

    public func edit() {
        draft = profile
        savedFields = []
        isEditing = true
    }

    public func cancel() {
        draft = profile
        activeField = nil
        isEditing = false
    }

    public func save() {
        guard isEditing, canSave else { return }
        var clean = draft
        for field in InlineEditProfileField.allCases {
            clean[keyPath: field.keyPath] = clean[keyPath: field.keyPath].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        clean.username = clean.username.lowercased().filter { !$0.isWhitespace && $0 != "@" }
        savedFields = Set(InlineEditProfileField.allCases.filter { clean[keyPath: $0.keyPath] != profile[keyPath: $0.keyPath] })
        profile = clean
        draft = clean
        activeField = nil
        isEditing = false
        saveCount += 1
    }

    public func reset(to profile: InlineEditProfileFields) {
        self.profile = profile
        draft = profile
        activeField = nil
        savedFields = []
        isEditing = false
    }
}

// MARK: - View

/// Profile rows that morph in place into editable fields. Tapping Edit swaps
/// each row's layout (label beside value → label above a field) through
/// `AnyLayout`, so the label slides up and the value's container grows into a
/// text field in one spring, while the Edit button morphs into a filled Save.
/// Saving morphs back, shows the new values and pulses a check with a success haptic.
public struct InlineEditProfile: View {
    @Bindable var model: InlineEditProfileModel
    var tint: Color
    var onSave: (InlineEditProfileFields) -> Void

    @FocusState private var focus: InlineEditProfileField?
    @State private var showSaved = false
    @State private var savedTask: Task<Void, Never>?

    private let morph = Animation.spring(response: 0.5, dampingFraction: 0.82)

    public init(
        model: InlineEditProfileModel,
        tint: Color = .accentColor,
        onSave: @escaping (InlineEditProfileFields) -> Void = { _ in }
    ) {
        self.model = model
        self.tint = tint
        self.onSave = onSave
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header

            VStack(spacing: model.isEditing ? 14 : 0) {
                ForEach(InlineEditProfileField.allCases) { field in
                    row(field)
                    if field != InlineEditProfileField.allCases.last {
                        Divider()
                            .padding(.leading, 16)
                            .opacity(model.isEditing ? 0 : 1)
                            .frame(height: model.isEditing ? 0 : nil)
                    }
                }
            }
            .padding(.vertical, model.isEditing ? 16 : 2)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
        }
        .animation(morph, value: model.isEditing)
        .animation(.easeOut(duration: 0.2), value: model.activeField)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: showSaved)
        .onChange(of: focus) { _, field in model.activeField = field }
        .onChange(of: model.isEditing) { _, editing in if !editing { focus = nil } }
        .onChange(of: model.saveCount) { _, _ in confirmSave() }
        .sensoryFeedback(.impact(weight: .light), trigger: model.isEditing) { _, editing in editing }
        .sensoryFeedback(.success, trigger: model.saveCount)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(LinearGradient(
                    colors: [Color(red: 1.0, green: 0.6, blue: 0.4), Color(red: 0.88, green: 0.32, blue: 0.42)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                // Follows the draft, so the monogram updates as you type the name.
                Text(initials(model.isEditing ? model.draft.name : model.profile.name))
                    .font(.system(size: 19, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
            }
            .frame(width: 52, height: 52)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(model.isEditing ? "Editing profile" : "Profile")
                    .font(.headline)
                    .contentTransition(.interpolate)
                Text(showSaved ? "Changes saved" : "Visible to everyone")
                    .font(.caption)
                    .foregroundStyle(showSaved ? Color.green : Color.secondary)
                    .contentTransition(.interpolate)
            }

            Spacer(minLength: 8)

            if model.isEditing {
                Button("Cancel") { model.cancel() }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            actionButton
        }
    }

    /// One capsule that morphs Edit (tinted text) → Save (filled) → Saved ✓ (green).
    private var actionButton: some View {
        let filled = model.isEditing || showSaved
        let title = showSaved ? "Saved" : (model.isEditing ? "Save" : "Edit")
        return Button {
            if model.isEditing { model.save() } else { model.edit() }
        } label: {
            HStack(spacing: 5) {
                if showSaved {
                    Image(systemName: "checkmark")
                        .fontWeight(.bold)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
                Text(title).contentTransition(.interpolate)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(filled ? Color.white : tint)
            .padding(.horizontal, filled ? 18 : 14)
            .frame(height: 36)
            .background(Capsule().fill(showSaved ? Color.green : (model.isEditing ? tint : tint.opacity(0.12))))
        }
        .buttonStyle(.plain)
        .disabled(model.isEditing && !model.canSave)
        .opacity(model.isEditing && !model.canSave ? 0.5 : 1)
        // Check pulse: a ring bursts out of the button on every save.
        .keyframeAnimator(initialValue: CGFloat(0), trigger: model.saveCount) { content, t in
            content
                .scaleEffect(1 + 0.1 * sin(t * .pi))
                .background {
                    Capsule()
                        .stroke(Color.green, lineWidth: 2)
                        .scaleEffect(1 + t * 0.45)
                        .opacity(t == 0 ? 0 : Double(1 - t))
                }
        } keyframes: { _ in
            KeyframeTrack { LinearKeyframe(1, duration: 0.6, timingCurve: .easeOut) }
        }
        .accessibilityLabel(model.isEditing ? "Save profile" : (showSaved ? "Profile saved" : "Edit profile"))
    }

    // MARK: Rows

    private func row(_ field: InlineEditProfileField) -> some View {
        let editing = model.isEditing
        let active = editing && model.activeField == field
        let justSaved = showSaved && model.savedFields.contains(field)
        // Same children, different layout: SwiftUI animates each child to its new frame.
        let layout = editing
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 7))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 16))

        return layout {
            HStack(spacing: 6) {
                Image(systemName: justSaved ? "checkmark.circle.fill" : field.symbol)
                    .foregroundStyle(justSaved ? Color.green : (active ? tint : Color.secondary))
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: justSaved)
                    .frame(width: 18)
                Text(field.title)
                    .foregroundStyle(active ? tint : Color.secondary)
            }
            .font(.footnote.weight(.medium))
            .fixedSize()

            value(field, editing: editing, active: active)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, editing ? 0 : 14)
        .background {
            // Changed rows glow green for a moment after saving.
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.green.opacity(justSaved ? 0.1 : 0))
                .padding(.horizontal, 6)
        }
        .contentShape(Rectangle())
        .onTapGesture { if editing { focus = field } }
    }

    private func value(_ field: InlineEditProfileField, editing: Bool, active: Bool) -> some View {
        ZStack(alignment: editing ? .leading : .trailing) {
            Text(display(field))
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .opacity(editing ? 0 : 1)
                .blur(radius: editing ? 3 : 0)
                .accessibilityHidden(editing)

            HStack(alignment: .firstTextBaseline, spacing: 1) {
                if field == .username {
                    Text("@").foregroundStyle(.secondary)
                }
                TextField(field.title, text: $model.draft[dynamicMember: field.keyPath], axis: field == .bio ? .vertical : .horizontal)
                    .lineLimit(field == .bio ? 1...4 : 1...1)
                    .focused($focus, equals: field)
                    .textInputAutocapitalization(field == .username ? .never : .words)
                    .autocorrectionDisabled(field == .username)
                    .submitLabel(field == .bio ? .return : .next)
                    .onSubmit { focusNext(after: field) }
            }
            .opacity(editing ? 1 : 0)
            .blur(radius: editing ? 0 : 3)
            .allowsHitTesting(editing)
            .accessibilityHidden(!editing)
        }
        .font(.body)
        .frame(maxWidth: .infinity, alignment: editing ? .leading : .trailing)
        // The value's container grows into a field.
        .padding(.horizontal, editing ? 12 : 0)
        .padding(.vertical, editing ? 11 : 0)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.tertiarySystemFill))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(tint, lineWidth: active ? 1.5 : 0)
                )
                .opacity(editing ? 1 : 0)
        }
    }

    // MARK: Logic

    private func display(_ field: InlineEditProfileField) -> String {
        let text = model.profile[keyPath: field.keyPath]
        return field == .username ? "@\(text)" : text
    }

    private func initials(_ name: String) -> String {
        let value = name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
        return value.isEmpty ? "?" : value
    }

    private func focusNext(after field: InlineEditProfileField) {
        let all = InlineEditProfileField.allCases
        guard let index = all.firstIndex(of: field), index + 1 < all.count else { focus = nil; return }
        focus = all[index + 1]
    }

    private func confirmSave() {
        onSave(model.profile)
        showSaved = true
        savedTask?.cancel()
        savedTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled else { return }
            showSaved = false
        }
    }
}

// MARK: - Preview

#Preview("Inline Edit Profile") {
    @Previewable @State var model = InlineEditProfileModel()

    ScrollView {
        InlineEditProfile(model: model).padding(20)
    }
    .background(Color(.systemGroupedBackground))
}
