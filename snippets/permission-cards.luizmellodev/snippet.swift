import SwiftUI

// MARK: - Model

public enum PermissionCardsDecision: String, Hashable {
    case allowed, skipped
}

/// Which animated illustration a card shows in its hero area.
public enum PermissionCardsIllustration: Hashable {
    case notifications
    case location
    case photos
    /// Any other permission: a single symbol with a periodic bounce.
    case symbol(String)
}

public struct PermissionCardsRequest: Identifiable, Hashable {
    public let id: String
    let title: String
    let message: String
    let allowTitle: String
    let tint: Color
    let illustration: PermissionCardsIllustration

    public init(id: String, title: String, message: String, allowTitle: String = "Allow", tint: Color, illustration: PermissionCardsIllustration) {
        self.id = id
        self.title = title
        self.message = message
        self.allowTitle = allowTitle
        self.tint = tint
        self.illustration = illustration
    }

    public static let samples: [PermissionCardsRequest] = [
        PermissionCardsRequest(
            id: "notifications",
            title: "Stay in the loop",
            message: "Get a gentle nudge when you're close to your reading goal or a friend shares a book.",
            allowTitle: "Turn On Notifications",
            tint: .orange,
            illustration: .notifications
        ),
        PermissionCardsRequest(
            id: "location",
            title: "Find nearby bookstores",
            message: "Your location is used only while the app is open, to show independent shops around you.",
            allowTitle: "Allow While Using",
            tint: .blue,
            illustration: .location
        ),
        PermissionCardsRequest(
            id: "photos",
            title: "Scan your bookshelf",
            message: "Pick photos of your shelves and we'll add every spine we recognize to your library.",
            allowTitle: "Allow Photo Access",
            tint: .green,
            illustration: .photos
        ),
    ]
}

// MARK: - Stack

/// A deck of permission requests. The top card's illustration animates; Allow
/// flings it off to the right and Not now to the left (you can also swipe it),
/// the cards behind spring forward, and every decision is reported through
/// `onDecision`. When the deck is empty an "all set" state appears.
///
/// Pass a `decisions` binding to drive or reset the deck from outside; decisions
/// made that way are reported through `onDecision` too.
public struct PermissionCards: View {
    let requests: [PermissionCardsRequest]
    let onDecision: (PermissionCardsRequest, PermissionCardsDecision) -> Void
    var onFinish: () -> Void
    private var externalDecisions: Binding<[String: PermissionCardsDecision]>?

    @State private var localDecisions: [String: PermissionCardsDecision] = [:]
    @State private var drag: CGSize = .zero
    @State private var width: CGFloat = 360

    private let flingThreshold: CGFloat = 110

    public init(
        requests: [PermissionCardsRequest] = PermissionCardsRequest.samples,
        onDecision: @escaping (PermissionCardsRequest, PermissionCardsDecision) -> Void = { _, _ in },
        onFinish: @escaping () -> Void = {}
    ) {
        self.requests = requests
        self.onDecision = onDecision
        self.onFinish = onFinish
        self.externalDecisions = nil
    }

    public init(
        requests: [PermissionCardsRequest] = PermissionCardsRequest.samples,
        decisions: Binding<[String: PermissionCardsDecision]>,
        onDecision: @escaping (PermissionCardsRequest, PermissionCardsDecision) -> Void = { _, _ in },
        onFinish: @escaping () -> Void = {}
    ) {
        self.requests = requests
        self.onDecision = onDecision
        self.onFinish = onFinish
        self.externalDecisions = decisions
    }

    private var decisions: [String: PermissionCardsDecision] {
        externalDecisions?.wrappedValue ?? localDecisions
    }

    private var topIndex: Int? { requests.firstIndex { decisions[$0.id] == nil } }

    public var body: some View {
        ZStack {
            if topIndex == nil {
                PermissionCardsDoneView()
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
            }

            ForEach(Array(requests.enumerated()), id: \.element.id) { index, request in
                card(request, index: index)
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .animation(.spring(response: 0.5, dampingFraction: 0.78), value: decisions)
        .sensoryFeedback(trigger: decisions) { old, new in feedback(old: old, new: new) }
        .onChange(of: decisions) { old, new in report(old: old, new: new) }
    }

    @ViewBuilder
    private func card(_ request: PermissionCardsRequest, index: Int) -> some View {
        let decision = decisions[request.id]
        let depth = index - (topIndex ?? requests.count)
        let isTop = decision == nil && depth == 0

        PermissionCardsCard(
            request: request,
            isActive: isTop,
            onAllow: { decide(request, .allowed) },
            onSkip: { decide(request, .skipped) }
        )
        .scaleEffect(decision == nil ? 1 - CGFloat(max(depth, 0)) * 0.06 : 1)
        .offset(offset(decision: decision, depth: depth, isTop: isTop))
        .rotationEffect(rotation(decision: decision, isTop: isTop))
        .opacity(decision == nil && depth > 2 ? 0 : 1)
        .zIndex(Double(requests.count - index))
        .allowsHitTesting(isTop)
        .accessibilityHidden(!isTop)
        .gesture(isTop ? dragGesture(request) : nil)
    }

    // MARK: Layout

    private func offset(decision: PermissionCardsDecision?, depth: Int, isTop: Bool) -> CGSize {
        switch decision {
        case .allowed: return CGSize(width: width * 1.4, height: -40)
        case .skipped: return CGSize(width: -width * 1.4, height: -40)
        case nil:
            if isTop { return drag }
            return CGSize(width: 0, height: CGFloat(max(depth, 0)) * 18)
        }
    }

    private func rotation(decision: PermissionCardsDecision?, isTop: Bool) -> Angle {
        switch decision {
        case .allowed: return .degrees(18)
        case .skipped: return .degrees(-18)
        case nil: return .degrees(isTop ? Double(drag.width / 22) : 0)
        }
    }

    // MARK: Logic

    private func dragGesture(_ request: PermissionCardsRequest) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { drag = CGSize(width: $0.translation.width, height: $0.translation.height * 0.25) }
            .onEnded { value in
                if value.translation.width > flingThreshold {
                    decide(request, .allowed)
                } else if value.translation.width < -flingThreshold {
                    decide(request, .skipped)
                } else {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.65)) { drag = .zero }
                }
            }
    }

    private func decide(_ request: PermissionCardsRequest, _ decision: PermissionCardsDecision) {
        guard decisions[request.id] == nil else { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) {
            drag = .zero
            if let externalDecisions {
                externalDecisions.wrappedValue[request.id] = decision
            } else {
                localDecisions[request.id] = decision
            }
        }
    }

    /// Reports every newly added decision, whether it came from a tap, a swipe or the binding.
    private func report(old: [String: PermissionCardsDecision], new: [String: PermissionCardsDecision]) {
        for request in requests {
            if let decision = new[request.id], old[request.id] == nil {
                onDecision(request, decision)
            }
        }
        let wasDone = requests.allSatisfy { old[$0.id] != nil }
        let isDone = requests.allSatisfy { new[$0.id] != nil }
        if isDone && !wasDone { onFinish() }
    }

    private func feedback(old: [String: PermissionCardsDecision], new: [String: PermissionCardsDecision]) -> SensoryFeedback? {
        guard new.count > old.count else { return nil }
        if requests.allSatisfy({ new[$0.id] != nil }) { return .success }
        let latest = new.first { old[$0.key] == nil }?.value
        return latest == .allowed ? .impact(weight: .medium) : .impact(weight: .light)
    }
}

// MARK: - Card

private struct PermissionCardsCard: View {
    let request: PermissionCardsRequest
    let isActive: Bool
    let onAllow: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PermissionCardsHero(request: request, isActive: isActive)
                .frame(height: 200)
                .frame(maxWidth: .infinity)
                .background(
                    LinearGradient(colors: [request.tint.opacity(0.2), request.tint.opacity(0.06)], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                )
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(10)

            VStack(spacing: 8) {
                Text(request.title)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                Text(request.message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.top, 10)

            Spacer(minLength: 16)

            VStack(spacing: 4) {
                Button(action: onAllow) {
                    Text(request.allowTitle)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Capsule().fill(request.tint.gradient))
                }
                .buttonStyle(PermissionCardsPressStyle())

                Button(action: onSkip) {
                    Text("Not now")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PermissionCardsPressStyle())
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 14)
        }
        .frame(height: 460)
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Color.primary.opacity(0.06), lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 24, y: 12)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: request.allowTitle, onAllow)
        .accessibilityAction(named: "Not now", onSkip)
    }
}

// MARK: - Illustrations

/// Animated hero art. Animations only run while the card is on top.
private struct PermissionCardsHero: View {
    let request: PermissionCardsRequest
    let isActive: Bool

    var body: some View {
        Group {
            switch request.illustration {
            case .notifications: notifications
            case .location: location
            case .photos: photos
            case .symbol(let name): single(name)
            }
        }
        .accessibilityHidden(true)
    }

    // Banners drop in from above while the bell rings.
    private var notifications: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                banner(title: "Margins", body: "12 pages to hit today's goal", delay: 0.1)
                banner(title: "Ana shared a book", body: "\"The Overstory\" was added to Fiction", delay: 0.22)
                    .scaleEffect(0.93)
                    .opacity(0.75)
            }
            Image(systemName: "bell.badge.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(.red, request.tint)
                .font(.system(size: 46, weight: .semibold))
                .symbolEffect(.wiggle, options: .repeat(.periodic(delay: 0.9)), isActive: isActive)
        }
    }

    private func banner(title: String, body: String, delay: Double) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(request.tint.gradient)
                .frame(width: 28, height: 28)
                .overlay(Image(systemName: "book.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.caption.weight(.semibold))
                Text(body).font(.caption2).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            Text("now").font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(width: 250)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
        .offset(y: isActive ? 0 : -40)
        .opacity(isActive ? 1 : 0)
        .animation(.spring(response: 0.55, dampingFraction: 0.7).delay(isActive ? delay : 0), value: isActive)
    }

    // A pin on a street grid with radar rings pulsing out of it.
    private var location: some View {
        ZStack {
            PermissionCardsStreetGrid()
                .stroke(request.tint.opacity(0.18), lineWidth: 6)

            TimelineView(.animation(paused: !isActive)) { context in
                let time = context.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(0..<3, id: \.self) { ring in
                        let t = (time / 2.2 + Double(ring) / 3).truncatingRemainder(dividingBy: 1)
                        Circle()
                            .stroke(request.tint.opacity(isActive ? 0.55 * (1 - t) : 0), lineWidth: 2)
                            .frame(width: 60 + 170 * t, height: 60 + 170 * t)
                    }
                }
            }

            Image(systemName: "location.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(Circle().fill(request.tint.gradient))
                .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                .shadow(color: request.tint.opacity(0.45), radius: 12, y: 6)
                .symbolEffect(.bounce, options: .repeat(.periodic(delay: 1.2)), isActive: isActive)
                .scaleEffect(isActive ? 1 : 0.8)
                .animation(.spring(response: 0.5, dampingFraction: 0.6), value: isActive)
        }
    }

    // Three photo tiles fan out like a hand of cards.
    private var photos: some View {
        let tiles: [(String, [Color])] = [
            ("mountain.2.fill", [Color(red: 0.36, green: 0.62, blue: 0.95), Color(red: 0.2, green: 0.4, blue: 0.75)]),
            ("sun.max.fill", [Color(red: 1.0, green: 0.72, blue: 0.3), Color(red: 0.98, green: 0.45, blue: 0.3)]),
            ("leaf.fill", [Color(red: 0.4, green: 0.8, blue: 0.5), Color(red: 0.15, green: 0.55, blue: 0.4)]),
        ]
        return ZStack {
            ForEach(tiles.indices, id: \.self) { index in
                let spread = Double(index - 1)
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(LinearGradient(colors: tiles[index].1, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 96, height: 120)
                    .overlay {
                        Image(systemName: tiles[index].0)
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundStyle(.white)
                            .symbolEffect(.breathe, isActive: isActive && index == 1)
                    }
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white, lineWidth: 3))
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                    .rotationEffect(.degrees(isActive ? spread * 14 : 0), anchor: .bottom)
                    .offset(x: isActive ? spread * 62 : 0, y: isActive ? abs(spread) * 10 : 0)
                    .zIndex(index == 1 ? 1 : 0)
                    .animation(.spring(response: 0.6, dampingFraction: 0.62).delay(isActive ? 0.1 + abs(spread) * 0.08 : 0), value: isActive)
            }
        }
    }

    private func single(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 54, weight: .semibold))
            .foregroundStyle(request.tint.gradient)
            .frame(width: 110, height: 110)
            .background(Circle().fill(.background))
            .symbolEffect(.bounce, options: .repeat(.periodic(delay: 1.2)), isActive: isActive)
    }
}

/// A few crossing streets for the location card's map backdrop.
private struct PermissionCardsStreetGrid: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for fraction in [0.18, 0.55, 0.85] {
            path.move(to: CGPoint(x: rect.minX, y: rect.height * fraction))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.height * fraction + 24))
        }
        for fraction in [0.22, 0.62] {
            path.move(to: CGPoint(x: rect.width * fraction, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.width * fraction - 30, y: rect.maxY))
        }
        return path
    }
}

private struct PermissionCardsDoneView: View {
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 60, weight: .semibold))
                .foregroundStyle(.green.gradient)
                .symbolEffect(.bounce, value: appeared)
            Text("You're all set")
                .font(.title2.bold())
            Text("You can change these anytime in Settings.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .onAppear { appeared = true }
        .accessibilityElement(children: .combine)
    }
}

private struct PermissionCardsPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Preview

#Preview("Permission Cards") {
    PermissionCards { request, decision in
        print("\(request.id): \(decision.rawValue)")
    }
    .padding(24)
    .frame(maxHeight: .infinity)
    .background(Color(.systemGroupedBackground))
}
