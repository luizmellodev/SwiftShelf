import SwiftUI

// MARK: - Model

/// One message in a `ChatComposer` thread.
public struct ChatComposerMessage: Identifiable, Equatable {
    public let id: UUID
    public let text: String
    public let isOutgoing: Bool

    public init(_ text: String, isOutgoing: Bool, id: UUID = UUID()) {
        self.id = id
        self.text = text
        self.isOutgoing = isOutgoing
    }

    public static let samples: [ChatComposerMessage] = [
        .init("Are we still on for dinner tonight?", isOutgoing: false),
        .init("Yes! I booked the place by the river", isOutgoing: true),
        .init("The one with the rooftop terrace?", isOutgoing: false),
        .init("That's the one. Table for four at 7:30", isOutgoing: true),
        .init("Perfect. Marta is bringing her brother too, hope that's ok", isOutgoing: false),
    ]

    /// Canned replies the other side "types" after each message you send.
    public static let sampleReplies: [String] = [
        "Amazing. I'll text you when I'm parking",
        "Ha, deal. First round is on me then",
        "Running 5 min late, order the bread",
    ]
}

/// The in-flight copy of a message travelling from the composer into the thread.
private struct ChatComposerFlight: Equatable {
    let id: UUID
    let text: String
    let from: CGRect
    var to: CGRect
}

// MARK: - Chat Composer

/// A messaging screen: a thread of bubbles plus a composer that grows with
/// your text. The send button morphs in (scale + symbol swap) only once
/// there's something to send. On send, the text lifts out of the field and
/// flies into a brand-new bubble at the bottom of the thread while the
/// bubble's tail forms, then the other side shows a typing indicator and
/// its reply pops in.
public struct ChatComposer: View {
    let replies: [String]
    var placeholder: String
    var accent: Color
    var maxLines: Int
    var autoTypeMessage: String?
    var autoTypeDelay: Double
    let onSend: (String) -> Void

    @State private var messages: [ChatComposerMessage]
    @State private var draft = ""
    @State private var flight: ChatComposerFlight?
    @State private var landed = false
    /// The freshly sent bubble: hidden while its flying copy is on the way.
    @State private var landingID: UUID?
    @State private var landingFrame: CGRect = .zero
    @State private var fieldFrame: CGRect = .zero
    @State private var isTyping = false
    @State private var replyIndex = 0
    @State private var sendCount = 0
    @State private var replyCount = 0
    @State private var scroll = ScrollPosition(edge: .bottom)
    @State private var replyTask: Task<Void, Never>?
    @State private var autoTask: Task<Void, Never>?

    private let space = "ChatComposerSpace"

    /// - Parameters:
    ///   - messages: The initial thread.
    ///   - replies: Replies cycled through after each message you send. Pass `[]` for no auto-reply.
    ///   - maxLines: The composer grows up to this many lines, then scrolls.
    ///   - autoTypeMessage: When set, this text is typed and sent automatically after `autoTypeDelay` (demos, onboarding).
    public init(
        messages: [ChatComposerMessage] = ChatComposerMessage.samples,
        replies: [String] = ChatComposerMessage.sampleReplies,
        placeholder: String = "Message",
        accent: Color = Color(red: 0.0, green: 0.48, blue: 1.0),
        maxLines: Int = 5,
        autoTypeMessage: String? = nil,
        autoTypeDelay: Double = 0.8,
        onSend: @escaping (String) -> Void = { _ in }
    ) {
        _messages = State(initialValue: messages)
        self.replies = replies
        self.placeholder = placeholder
        self.accent = accent
        self.maxLines = max(1, maxLines)
        self.autoTypeMessage = autoTypeMessage
        self.autoTypeDelay = autoTypeDelay
        self.onSend = onSend
    }

    private var hasText: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    public var body: some View {
        VStack(spacing: 0) {
            thread
            composer
        }
        .coordinateSpace(.named(space))
        .overlay(alignment: .topLeading) { flyingBubble }
        .background(Color(.systemBackground))
        .sensoryFeedback(.impact(weight: .light), trigger: sendCount)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: replyCount)
        .onAppear(perform: startAutoType)
        .onDisappear {
            autoTask?.cancel()
            replyTask?.cancel()
        }
    }

    // MARK: Thread

    private var thread: some View {
        ScrollView {
            VStack(spacing: 3) {
                Text("Today 9:41")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 10)

                ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                    let isLast = index == messages.count - 1
                    let showsTail = isLast || messages[index + 1].isOutgoing != message.isOutgoing
                    let startsRun = index > 0 && messages[index - 1].isOutgoing != message.isOutgoing

                    ChatComposerBubble(message: message, showsTail: showsTail, accent: accent, space: space) { frame in
                        // The bubble itself (not its full-width row) so the
                        // flying copy lands on the exact text-hugging frame.
                        if message.id == landingID { landingFrame = frame }
                    }
                        .padding(.top, startsRun ? 8 : 0)
                        .opacity(message.id == landingID ? 0 : 1)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.5, anchor: message.isOutgoing ? .bottomTrailing : .bottomLeading)
                                .combined(with: .opacity),
                            removal: .opacity
                        ))
                }

                if isTyping {
                    ChatComposerTypingIndicator()
                        .padding(.top, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .transition(.scale(scale: 0.4, anchor: .bottomLeading).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
        .scrollPosition($scroll)
        .defaultScrollAnchor(.bottom)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: Composer

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Button {} label: {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(Color(.secondarySystemBackground), in: Circle())
            }
            .accessibilityLabel("Attachments")

            HStack(alignment: .bottom, spacing: 0) {
                TextField(placeholder, text: $draft, axis: .vertical)
                    .font(.body)
                    .lineLimit(1...maxLines)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .opacity(flight == nil ? 1 : 0)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { fieldFrame = $0 }
                    .accessibilityLabel("Message")

                sendButton
                    .padding(3)
            }
            .background {
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .strokeBorder(Color(.separator), lineWidth: 1)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.bar)
        .animation(.snappy(duration: 0.22), value: draft)
    }

    /// Mic when empty; morphs into a filled arrow when there's text.
    private var sendButton: some View {
        Button(action: send) {
            Image(systemName: hasText ? "arrow.up" : "mic")
                .font(.system(size: 15, weight: .bold))
                .contentTransition(.symbolEffect(.replace.downUp))
                .foregroundStyle(hasText ? Color.white : Color.secondary)
                .frame(width: 30, height: 30)
                .background {
                    Circle()
                        .fill(accent)
                        .scaleEffect(hasText ? 1 : 0.2)
                        .opacity(hasText ? 1 : 0)
                }
        }
        .buttonStyle(.plain)
        .disabled(!hasText)
        .animation(.spring(response: 0.32, dampingFraction: 0.6), value: hasText)
        .accessibilityLabel(hasText ? "Send" : "Dictate")
    }

    // MARK: Flight

    /// The flying copy is laid out exactly like a thread bubble (same text,
    /// padding and max width), so it has its final size, colors and wrapping
    /// from the first frame. Only its position animates: from the text's spot
    /// in the field to the landed bubble, while the tail grows. When it lands
    /// it sits pixel-for-pixel on the real bubble, so the swap is invisible.
    @ViewBuilder
    private var flyingBubble: some View {
        if let flight {
            let origin = landed ? flight.to.origin : flight.from.origin
            ChatComposerBubbleBody(text: flight.text, isOutgoing: true, tail: landed ? 1 : 0, accent: accent)
                .frame(maxWidth: ChatComposerBubble.maxWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .offset(x: origin.x, y: origin.y)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: Logic

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, flight == nil else { return }
        let message = ChatComposerMessage(text, isOutgoing: true)
        let from = fieldFrame

        // Insert the real bubble invisibly (so the thread lays out around it)
        // and start a flying copy exactly where the text sat in the field.
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            replyTask?.cancel()
            isTyping = false
            landingID = message.id
            landed = false
            messages.append(message)
            flight = ChatComposerFlight(id: message.id, text: text, from: from, to: from)
            scroll.scrollTo(edge: .bottom)
        }
        draft = ""
        sendCount += 1
        onSend(text)

        Task { @MainActor in
            // One layout pass so the new bubble reports its final frame.
            try? await Task.sleep(for: .milliseconds(50))
            guard flight?.id == message.id else { return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) {
                flight?.to = landingFrame
                landed = true
            } completion: {
                landingID = nil
                flight = nil
                scheduleReply()
            }
        }
    }

    private func scheduleReply() {
        guard !replies.isEmpty else { return }
        replyTask?.cancel()
        replyTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.35))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { isTyping = true }
            try? await Task.sleep(for: .seconds(1.3))
            guard !Task.isCancelled else { return }
            let reply = ChatComposerMessage(replies[replyIndex % replies.count], isOutgoing: false)
            replyIndex += 1
            withAnimation(.spring(response: 0.4, dampingFraction: 0.68)) {
                isTyping = false
                messages.append(reply)
            }
            replyCount += 1
        }
    }

    private func startAutoType() {
        guard let message = autoTypeMessage, autoTask == nil else { return }
        autoTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(autoTypeDelay))
            for character in message {
                guard !Task.isCancelled else { return }
                draft.append(character)
                try? await Task.sleep(for: .milliseconds(32))
            }
            try? await Task.sleep(for: .seconds(0.25))
            guard !Task.isCancelled else { return }
            send()
        }
    }
}

// MARK: - Bubble

private struct ChatComposerBubble: View {
    static let maxWidth: CGFloat = 280

    let message: ChatComposerMessage
    let showsTail: Bool
    let accent: Color
    let space: String
    /// Reports the bubble's own frame (in `space`), not the full-width row.
    let onFrame: (CGRect) -> Void

    var body: some View {
        ChatComposerBubbleBody(text: message.text, isOutgoing: message.isOutgoing, tail: showsTail ? 1 : 0, accent: accent)
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: showsTail)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { onFrame($0) }
            .frame(maxWidth: Self.maxWidth, alignment: message.isOutgoing ? .trailing : .leading)
            .frame(maxWidth: .infinity, alignment: message.isOutgoing ? .trailing : .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel((message.isOutgoing ? "You: " : "Them: ") + message.text)
    }
}

/// Text + padding + bubble shape. Shared by thread bubbles and the flying
/// copy so both lay out identically.
private struct ChatComposerBubbleBody: View {
    let text: String
    let isOutgoing: Bool
    let tail: CGFloat
    let accent: Color

    var body: some View {
        Text(text)
            .font(.body)
            .foregroundStyle(isOutgoing ? Color.white : Color.primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background {
                ChatComposerBubbleShape(isOutgoing: isOutgoing, tail: tail)
                    .fill(isOutgoing ? AnyShapeStyle(accent.gradient) : AnyShapeStyle(Color(.secondarySystemBackground)))
            }
    }
}

/// A rounded bubble whose tail grows out of the bottom corner as `tail`
/// goes 0 → 1 (animatable, so the tail "forms" when a bubble lands).
struct ChatComposerBubbleShape: Shape {
    var isOutgoing: Bool
    var tail: CGFloat

    var animatableData: CGFloat {
        get { tail }
        set { tail = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let body = Path(roundedRect: rect, cornerRadius: min(18, rect.height / 2), style: .continuous)
        guard tail > 0.01 else { return body }

        // Built for the trailing side, every point scaled toward a hidden
        // anchor inside the corner so the tail grows out of the bubble.
        let anchor = CGPoint(x: rect.maxX - 10, y: rect.maxY - 9)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: anchor.x + (x - anchor.x) * tail, y: anchor.y + (y - anchor.y) * tail)
        }
        var t = Path()
        t.move(to: p(rect.maxX - 5, rect.maxY - 17))
        t.addQuadCurve(to: p(rect.maxX + 5, rect.maxY), control: p(rect.maxX - 3, rect.maxY - 3))
        t.addQuadCurve(to: p(rect.maxX - 17, rect.maxY - 1), control: p(rect.maxX - 7, rect.maxY + 0.5))
        t.closeSubpath()

        var shape = body.union(t)
        if !isOutgoing {
            shape = shape.applying(CGAffineTransform(translationX: rect.minX + rect.maxX, y: 0).scaledBy(x: -1, y: 1))
        }
        return shape
    }
}

// MARK: - Typing Indicator

/// Three dots bouncing in sequence inside an incoming bubble.
private struct ChatComposerTypingIndicator: View {
    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { i in
                    let wave = max(0, sin(t * 2 * .pi * 1.3 - Double(i) * 0.7))
                    Circle()
                        .fill(Color.secondary)
                        .frame(width: 8, height: 8)
                        .offset(y: -4 * wave)
                        .opacity(0.45 + 0.55 * wave)
                }
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 14)
        .background {
            ChatComposerBubbleShape(isOutgoing: false, tail: 1)
                .fill(Color(.secondarySystemBackground))
        }
        .accessibilityLabel("Typing")
    }
}

// MARK: - Preview

#Preview("Chat Composer") {
    NavigationStack {
        ChatComposer(autoTypeMessage: "Of course! The more the merrier")
            .navigationTitle("Marta")
            .navigationBarTitleDisplayMode(.inline)
    }
}
