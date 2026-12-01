import SwiftUI

// MARK: - Model

/// A tapback-style reaction drawn with an SF Symbol.
public struct ReactionPickerReaction: Identifiable, Hashable {
    public var id: String { label }
    let label: String
    let systemImage: String
    let tint: Color

    public init(label: String, systemImage: String, tint: Color) {
        self.label = label
        self.systemImage = systemImage
        self.tint = tint
    }

    public static let samples: [ReactionPickerReaction] = [
        .init(label: "Love", systemImage: "heart.fill", tint: .pink),
        .init(label: "Like", systemImage: "hand.thumbsup.fill", tint: .blue),
        .init(label: "Dislike", systemImage: "hand.thumbsdown.fill", tint: .gray),
        .init(label: "Haha", systemImage: "face.smiling", tint: .orange),
        .init(label: "Wow", systemImage: "exclamationmark.2", tint: .red),
        .init(label: "Question", systemImage: "questionmark", tint: .purple),
    ]
}

public struct ReactionPickerMessage: Identifiable, Hashable {
    public let id: String
    let text: String
    let isOutgoing: Bool
    var reaction: ReactionPickerReaction?

    public init(id: String = UUID().uuidString, text: String, isOutgoing: Bool, reaction: ReactionPickerReaction? = nil) {
        self.id = id
        self.text = text
        self.isOutgoing = isOutgoing
        self.reaction = reaction
    }

    public static let samples: [ReactionPickerMessage] = [
        .init(id: "m1", text: "Are we still on for the climbing gym tomorrow?", isOutgoing: false),
        .init(id: "m2", text: "Yes! 7pm works. I booked the bouldering wall for an hour.", isOutgoing: true, reaction: ReactionPickerReaction.samples[1]),
        .init(id: "m3", text: "Perfect. I'll bring the chalk and the new shoes.", isOutgoing: false),
        .init(id: "m4", text: "Finally retiring the ones with the hole in the toe?", isOutgoing: true),
        .init(id: "m5", text: "They had a good run. Dinner after? There's a new ramen spot on 5th.", isOutgoing: false),
    ]
}

// MARK: - Thread

/// A chat thread with tapback reactions. Long-press a bubble and, without
/// lifting your finger, slide across the reaction bar: the reaction under
/// your finger magnifies, lifts and shows its name, with a selection tick
/// for each one you cross. Let go on one and it flies onto the bubble as a
/// badge. Release elsewhere and the bar stays open for a plain tap.
public struct ReactionPickerThread: View {
    let reactions: [ReactionPickerReaction]
    /// Plays a scripted long-press-and-drag once on appear (for demos).
    var autoplay: Bool
    var onReact: (ReactionPickerMessage, ReactionPickerReaction?) -> Void

    @State private var messages: [ReactionPickerMessage]
    @State private var frames: [String: CGRect] = [:]
    @State private var containerSize: CGSize = .zero
    @State private var focusedID: String?
    @State private var hovered: Int?
    @State private var flight: ReactionPickerFlight?
    /// Badge kept hidden until the flying copy lands on it.
    @State private var pendingBadgeID: String?
    @State private var landed = 0

    private let space = "ReactionPickerSpace"
    private let itemSize: CGFloat = 44
    private let barPadding: CGFloat = 6
    private let badgeSize: CGFloat = 30
    private let badgeLift: CGFloat = 12

    public init(
        messages: [ReactionPickerMessage] = ReactionPickerMessage.samples,
        reactions: [ReactionPickerReaction] = ReactionPickerReaction.samples,
        autoplay: Bool = false,
        onReact: @escaping (ReactionPickerMessage, ReactionPickerReaction?) -> Void = { _, _ in }
    ) {
        self._messages = State(initialValue: messages)
        self.reactions = reactions
        self.autoplay = autoplay
        self.onReact = onReact
    }

    public var body: some View {
        ZStack {
            thread
            focusOverlay
            flightView
        }
        .coordinateSpace(.named(space))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { containerSize = $0 }
        .modifier(ReactionPickerHaptics(hovered: hovered, focusedID: focusedID, landed: landed))
        .task {
            guard autoplay else { return }
            await playDemo()
        }
    }

    private var thread: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(messages) { message in
                    row(message)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 16)
        }
        .defaultScrollAnchor(.bottom)
        .scrollDisabled(focusedID != nil)
    }

    @ViewBuilder
    private var focusOverlay: some View {
        if let focusedID, let message = messages.first(where: { $0.id == focusedID }), let frame = frames[focusedID] {
            overlay(message: message, frame: frame)
        }
    }

    @ViewBuilder
    private var flightView: some View {
        if let flight {
            Image(systemName: flight.reaction.systemImage)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(flight.reaction.tint)
                .scaleEffect(flight.landed ? 0.62 : 1.5)
                .position(flight.landed ? flight.end : flight.start)
                .allowsHitTesting(false)
        }
    }

    // MARK: Rows

    private func row(_ message: ReactionPickerMessage) -> some View {
        HStack {
            if message.isOutgoing { Spacer(minLength: 56) }
            bubble(message, showsBadge: pendingBadgeID != message.id)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { frames[message.id] = $0 }
                .opacity(focusedID == message.id ? 0.001 : 1) // not 0: keeps the in-flight gesture alive
                .gesture(pressAndSlide(message))
                .accessibilityElement(children: .combine)
                .accessibilityHint("Long press to react")
                .accessibilityActions {
                    ForEach(reactions) { reaction in
                        Button(reaction.label) { apply(reaction, to: message.id) }
                    }
                }
            if !message.isOutgoing { Spacer(minLength: 56) }
        }
        .padding(.top, message.reaction == nil ? 0 : badgeLift)
    }

    private func bubble(_ message: ReactionPickerMessage, showsBadge: Bool) -> some View {
        let tail: CGFloat = 6, radius: CGFloat = 20
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: radius,
            bottomLeadingRadius: message.isOutgoing ? radius : tail,
            bottomTrailingRadius: message.isOutgoing ? tail : radius,
            topTrailingRadius: radius,
            style: .continuous
        )
        return Text(message.text)
            .font(.body)
            .foregroundStyle(message.isOutgoing ? .white : .primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(message.isOutgoing ? AnyShapeStyle(Color.blue.gradient) : AnyShapeStyle(Color(.secondarySystemFill)), in: shape)
            .overlay(alignment: message.isOutgoing ? .topLeading : .topTrailing) {
                if showsBadge, let reaction = message.reaction {
                    badge(reaction, outgoing: message.isOutgoing)
                        .offset(x: message.isOutgoing ? -badgeSize / 3 : badgeSize / 3, y: -badgeSize / 2 - 2)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
            }
    }

    private func badge(_ reaction: ReactionPickerReaction, outgoing: Bool) -> some View {
        Image(systemName: reaction.systemImage)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(reaction.tint)
            .symbolEffect(.bounce, value: landed)
            .frame(width: badgeSize, height: badgeSize)
            .background(Color(.systemBackground), in: Circle())
            .overlay { Circle().strokeBorder(Color(.separator).opacity(0.6), lineWidth: 0.5) }
            .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
            .accessibilityLabel("Reacted \(reaction.label)")
    }

    // MARK: Overlay

    private func overlay(message: ReactionPickerMessage, frame: CGRect) -> some View {
        let bar = barFrame(for: frame, outgoing: message.isOutgoing)
        return ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay { Color.black.opacity(0.18) }
                .ignoresSafeArea()
                .onTapGesture { dismiss() }
                .accessibilityLabel("Close reactions")
                .accessibilityAddTraits(.isButton)
                .transition(.opacity)

            bubble(message, showsBadge: true)
                .frame(width: frame.width, height: frame.height)
                .scaleEffect(1.04)
                .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
                .position(x: frame.midX, y: frame.midY)
                .allowsHitTesting(false)
                .transition(.identity)

            reactionBar(selected: message.reaction, messageID: message.id)
                .position(x: bar.midX, y: bar.midY)
                .transition(.scale(scale: 0.4, anchor: message.isOutgoing ? .bottomTrailing : .bottomLeading).combined(with: .opacity))
        }
    }

    private func reactionBar(selected: ReactionPickerReaction?, messageID: String) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(reactions.enumerated()), id: \.element.id) { index, reaction in
                let isHovered = hovered == index
                let isNeighbor = hovered.map { abs($0 - index) == 1 } ?? false
                Button { pick(index) } label: {
                    Image(systemName: reaction.systemImage)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(isHovered || selected == reaction ? reaction.tint : .secondary)
                        .frame(width: itemSize, height: itemSize)
                        .background {
                            if selected == reaction {
                                Circle().fill(reaction.tint.opacity(0.16))
                            }
                        }
                        .scaleEffect(isHovered ? 1.55 : (isNeighbor ? 1.12 : 1))
                        .offset(y: isHovered ? -16 : (isNeighbor ? -4 : 0))
                        .overlay(alignment: .top) {
                            if isHovered {
                                Text(reaction.label)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(.black.opacity(0.75), in: Capsule())
                                    .fixedSize()
                                    .offset(y: -50)
                                    .transition(.scale(scale: 0.6, anchor: .bottom).combined(with: .opacity))
                            }
                        }
                        .zIndex(isHovered ? 1 : 0)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(reaction.label)
                .accessibilityAddTraits(selected == reaction ? .isSelected : [])
            }
        }
        .padding(barPadding)
        .background(.regularMaterial, in: Capsule())
        .overlay { Capsule().strokeBorder(.white.opacity(0.15), lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
        .animation(.spring(response: 0.28, dampingFraction: 0.62), value: hovered)
    }

    // MARK: Gesture

    /// One continuous gesture: hold to open, then slide to hover, release to pick.
    private func pressAndSlide(_ message: ReactionPickerMessage) -> some Gesture {
        LongPressGesture(minimumDuration: 0.35, maximumDistance: 12)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(space)))
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                if focusedID != message.id { open(message.id) }
                if let drag { hovered = hoveredIndex(at: drag.location, message: message) }
            }
            .onEnded { value in
                guard case .second(true, _) = value else { return }
                if let hovered { pick(hovered) }
            }
    }

    private func hoveredIndex(at point: CGPoint, message: ReactionPickerMessage) -> Int? {
        guard let frame = frames[message.id] else { return nil }
        let bar = barFrame(for: frame, outgoing: message.isOutgoing)
        // A generous vertical band so the finger can sit above or below the bar.
        guard abs(point.y - bar.midY) < 70, point.x > bar.minX - 16, point.x < bar.maxX + 16 else { return nil }
        let index = Int((point.x - bar.minX - barPadding) / itemSize)
        return min(max(index, 0), reactions.count - 1)
    }

    // MARK: Layout

    private var barSize: CGSize {
        CGSize(width: CGFloat(reactions.count) * itemSize + barPadding * 2, height: itemSize + barPadding * 2)
    }

    /// Above the bubble, aligned with its sending side; below if there's no room on top.
    private func barFrame(for bubble: CGRect, outgoing: Bool) -> CGRect {
        let size = barSize
        var x = outgoing ? bubble.maxX - size.width : bubble.minX
        x = min(max(x, 10), max(10, containerSize.width - size.width - 10))
        var y = bubble.minY - size.height - 14
        if y < 50 { y = bubble.maxY + 14 }
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    // MARK: Actions

    private func open(_ id: String) {
        hovered = nil
        withAnimation(.spring(response: 0.36, dampingFraction: 0.72)) { focusedID = id }
    }

    private func dismiss() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
            focusedID = nil
            hovered = nil
        }
    }

    /// Closes the bar and flies the chosen reaction from the bar to the badge.
    private func pick(_ index: Int) {
        guard let id = focusedID, let message = messages.first(where: { $0.id == id }), let frame = frames[id] else { return }
        let reaction = reactions[index]
        // Tapping the current reaction again removes it.
        guard message.reaction != reaction else {
            apply(nil, to: id)
            dismiss()
            return
        }

        let bar = barFrame(for: frame, outgoing: message.isOutgoing)
        let start = CGPoint(x: bar.minX + barPadding + itemSize * (CGFloat(index) + 0.5), y: bar.midY - (hovered == index ? 16 : 0))
        // The row grows by `badgeLift` once it has a reaction, pushing the bubble down.
        let shift = message.reaction == nil ? badgeLift : 0
        let end = CGPoint(
            x: message.isOutgoing ? frame.minX + badgeSize / 2 - badgeSize / 3 : frame.maxX - badgeSize / 2 + badgeSize / 3,
            y: frame.minY + shift - 2
        )

        pendingBadgeID = id
        flight = ReactionPickerFlight(reaction: reaction, start: start, end: end)
        dismiss()
        apply(reaction, to: id)

        withAnimation(.spring(response: 0.48, dampingFraction: 0.74)) {
            flight?.landed = true
        } completion: {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                pendingBadgeID = nil
                flight = nil
            }
            landed += 1
        }
    }

    private func apply(_ reaction: ReactionPickerReaction?, to id: String) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            messages[index].reaction = reaction
        }
        onReact(messages[index], reaction)
    }

    /// Scripted long-press, slide across the bar, release on "Love".
    private func playDemo() async {
        try? await Task.sleep(for: .seconds(0.7))
        guard let target = messages.last(where: { !$0.isOutgoing }) else { return }
        open(target.id)
        try? await Task.sleep(for: .seconds(0.45))
        for index in [0, 1, 2, 3, 2, 1, 0] {
            hovered = index
            try? await Task.sleep(for: .seconds(0.17))
        }
        try? await Task.sleep(for: .seconds(0.25))
        pick(0)
    }
}

struct ReactionPickerHaptics: ViewModifier {
    let hovered: Int?
    let focusedID: String?
    let landed: Int

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(trigger: hovered, hoverFeedback)
            .sensoryFeedback(trigger: focusedID, openFeedback)
            .sensoryFeedback(.impact(weight: .light, intensity: 0.8), trigger: landed)
    }

    /// A selection tick for each reaction the finger crosses.
    private func hoverFeedback(_ old: Int?, _ new: Int?) -> SensoryFeedback? {
        new == nil ? nil : .selection
    }

    /// A firm tap when the bar opens.
    private func openFeedback(_ old: String?, _ new: String?) -> SensoryFeedback? {
        old == nil && new != nil ? .impact(weight: .medium) : nil
    }
}

struct ReactionPickerFlight {
    let reaction: ReactionPickerReaction
    let start: CGPoint
    let end: CGPoint
    var landed = false
}

// MARK: - Preview

#Preview("Reaction Picker") {
    ReactionPickerThread()
        .background(Color(.systemBackground))
}
