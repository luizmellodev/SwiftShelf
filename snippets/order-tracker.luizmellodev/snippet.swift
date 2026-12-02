import SwiftUI

// MARK: - Model

/// The delivery lifecycle, in order.
public enum OrderTrackerStatus: Int, CaseIterable, Identifiable, Comparable {
    case confirmed, preparing, onTheWay, delivered

    public var id: Int { rawValue }

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    public var title: String {
        switch self {
        case .confirmed: "Order confirmed"
        case .preparing: "Preparing"
        case .onTheWay: "On the way"
        case .delivered: "Delivered"
        }
    }

    public var systemImage: String {
        switch self {
        case .confirmed: "checkmark"
        case .preparing: "frying.pan.fill"
        case .onTheWay: "scooter"
        case .delivered: "house.fill"
        }
    }

    /// How far along the route the courier is at this status.
    public var routeProgress: Double {
        switch self {
        case .confirmed: 0
        case .preparing: 0.1
        case .onTheWay: 0.62
        case .delivered: 1
        }
    }

    /// The next status, or `nil` once delivered.
    public var next: OrderTrackerStatus? { OrderTrackerStatus(rawValue: rawValue + 1) }
}

/// The order being tracked.
public struct OrderTrackerOrder: Identifiable, Hashable {
    public let id: String
    public var storeName: String
    public var courierName: String
    public var courierDetail: String
    /// Minutes left at each status, indexed by `OrderTrackerStatus.rawValue`.
    public var etaMinutes: [Int]
    /// Time each status was reached, indexed by `OrderTrackerStatus.rawValue`.
    public var stepTimes: [String]
    /// One line of detail per status, indexed by `OrderTrackerStatus.rawValue`.
    public var stepDetails: [String]

    public init(id: String, storeName: String, courierName: String, courierDetail: String,
                etaMinutes: [Int], stepTimes: [String], stepDetails: [String]) {
        self.id = id
        self.storeName = storeName
        self.courierName = courierName
        self.courierDetail = courierDetail
        self.etaMinutes = etaMinutes
        self.stepTimes = stepTimes
        self.stepDetails = stepDetails
    }

    func eta(_ status: OrderTrackerStatus) -> Int { etaMinutes.indices.contains(status.rawValue) ? etaMinutes[status.rawValue] : 0 }
    func time(_ status: OrderTrackerStatus) -> String { stepTimes.indices.contains(status.rawValue) ? stepTimes[status.rawValue] : "" }
    func detail(_ status: OrderTrackerStatus) -> String { stepDetails.indices.contains(status.rawValue) ? stepDetails[status.rawValue] : "" }

    public static let samples: [OrderTrackerOrder] = [
        OrderTrackerOrder(
            id: "#4821",
            storeName: "Basil & Ember",
            courierName: "Marco R.",
            courierDetail: "Scooter · 4.9 rating",
            etaMinutes: [32, 24, 9, 0],
            stepTimes: ["12:04 PM", "12:09 PM", "12:24 PM", "12:36 PM"],
            stepDetails: ["Basil & Ember accepted your order", "Your food is being packed", "Marco picked up your order", "Left at your door"]
        )
    ]
}

// MARK: - Order Tracker

/// A delivery tracker driven by a single `status`.
///
/// A stylised map built from shapes draws the route with a trimmed stroke, and
/// the courier marker rides the same path (its position comes from trimming
/// the path and reading the end point, so both stay in lockstep while
/// animating). The step list fills its rail as statuses advance and the ETA
/// rolls with `numericText`.
public struct OrderTrackerView: View {
    let order: OrderTrackerOrder
    let status: OrderTrackerStatus
    var accent: Color

    public init(
        order: OrderTrackerOrder = OrderTrackerOrder.samples[0],
        status: OrderTrackerStatus,
        accent: Color = Color(red: 0.1, green: 0.66, blue: 0.47)
    ) {
        self.order = order
        self.status = status
        self.accent = accent
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                etaHeader
                OrderTrackerMap(progress: status.routeProgress, status: status, accent: accent, courierName: order.courierName, courierDetail: order.courierDetail)
                    .frame(height: 250)
                    // A calm ease (no overshoot) so the route never trims past its ends.
                    .animation(.easeInOut(duration: 1.0), value: status)
                steps
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .animation(.spring(response: 0.55, dampingFraction: 0.78), value: status)
        .sensoryFeedback(trigger: status) { _, new in
            new == .delivered ? .success : .impact(weight: .light)
        }
    }

    // MARK: ETA

    private var etaHeader: some View {
        let eta = order.eta(status)
        return VStack(alignment: .leading, spacing: 4) {
            Text(status == .delivered ? "Delivered at \(order.time(.delivered))" : "Arriving in")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
            Text(status == .delivered ? "Enjoy!" : "\(eta) min")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
            Text("Order \(order.id) · \(order.storeName)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Steps

    private var steps: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(OrderTrackerStatus.allCases) { step in
                stepRow(step)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
    }

    private func stepRow(_ step: OrderTrackerStatus) -> some View {
        let reached = step <= status
        let current = step == status
        return HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .stroke(accent.opacity(0.25), lineWidth: 6)
                        .scaleEffect(current && step != .delivered ? 1.25 : 0.9)
                        .opacity(current && step != .delivered ? 1 : 0)
                    Circle().fill(reached ? accent : Color(.tertiarySystemFill))
                    Image(systemName: step.systemImage)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(reached ? Color.white : Color.secondary)
                        .symbolEffect(.bounce, value: current)
                }
                .frame(width: 30, height: 30)

                if step.next != nil {
                    // The rail fills downward once the next status is reached.
                    ZStack(alignment: .top) {
                        Capsule().fill(Color(.tertiarySystemFill))
                        Capsule()
                            .fill(accent)
                            .scaleEffect(x: 1, y: step < status ? 1 : 0, anchor: .top)
                    }
                    .frame(width: 3, height: 26)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(step.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(reached ? Color.primary : Color.secondary)
                Text(order.detail(step))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 5)

            Spacer()

            Text(reached ? order.time(step) : "—")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
                .padding(.top, 7)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(current ? "Current" : (reached ? "Done" : "Upcoming"))
    }
}

// MARK: - Map

/// A shape-only city map: land, a river, a park, building blocks and streets.
private struct OrderTrackerMap: View {
    let progress: Double
    let status: OrderTrackerStatus
    let accent: Color
    let courierName: String
    let courierDetail: String

    @Environment(\.colorScheme) private var scheme

    /// Route corners in unit coordinates, running along the street grid.
    static let route: [CGPoint] = [
        CGPoint(x: 0.12, y: 0.82), CGPoint(x: 0.38, y: 0.82), CGPoint(x: 0.38, y: 0.5),
        CGPoint(x: 0.64, y: 0.5), CGPoint(x: 0.64, y: 0.2), CGPoint(x: 0.88, y: 0.2)
    ]
    private static let streetsX: [CGFloat] = [0.12, 0.38, 0.64, 0.88]
    private static let streetsY: [CGFloat] = [0.2, 0.5, 0.82]

    private var dark: Bool { scheme == .dark }
    private var land: Color { dark ? Color(red: 0.13, green: 0.14, blue: 0.16) : Color(red: 0.94, green: 0.93, blue: 0.9) }
    private var street: Color { dark ? Color(red: 0.25, green: 0.26, blue: 0.29) : .white }
    private var building: Color { dark ? Color(red: 0.18, green: 0.19, blue: 0.22) : Color(red: 0.88, green: 0.87, blue: 0.84) }
    private var park: Color { dark ? Color(red: 0.13, green: 0.26, blue: 0.18) : Color(red: 0.78, green: 0.9, blue: 0.74) }
    private var water: Color { dark ? Color(red: 0.11, green: 0.2, blue: 0.31) : Color(red: 0.7, green: 0.84, blue: 0.96) }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack(alignment: .topLeading) {
                land

                // River across the top-left corner.
                Path { p in
                    p.move(to: CGPoint(x: -20, y: size.height * 0.36))
                    p.addCurve(to: CGPoint(x: size.width * 0.5, y: -20),
                               control1: CGPoint(x: size.width * 0.18, y: size.height * 0.3),
                               control2: CGPoint(x: size.width * 0.3, y: size.height * 0.02))
                }
                .stroke(water, style: StrokeStyle(lineWidth: 26, lineCap: .round))

                blocks(in: size)

                // Streets.
                Path { p in
                    for x in Self.streetsX {
                        p.move(to: CGPoint(x: x * size.width, y: 0))
                        p.addLine(to: CGPoint(x: x * size.width, y: size.height))
                    }
                    for y in Self.streetsY {
                        p.move(to: CGPoint(x: 0, y: y * size.height))
                        p.addLine(to: CGPoint(x: size.width, y: y * size.height))
                    }
                }
                .stroke(street, lineWidth: 9)

                // Remaining route, dashed, then the travelled part on top.
                OrderTrackerRouteShape(points: Self.route)
                    .stroke(accent.opacity(0.45), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [2, 7]))
                OrderTrackerRouteShape(points: Self.route)
                    .trim(from: 0, to: progress)
                    .stroke(accent, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                    .shadow(color: accent.opacity(0.4), radius: 6)

                pin("bag.fill", at: Self.route[0], size: size, tint: Color(red: 0.95, green: 0.55, blue: 0.2), active: false)
                pin("house.fill", at: Self.route[Self.route.count - 1], size: size, tint: accent, active: status == .delivered)

                OrderTrackerCourierMarker(progress: progress, route: OrderTrackerRouteShape(points: Self.route).path(in: CGRect(origin: .zero, size: size)), accent: accent, moving: status == .onTheWay)
            }
            .frame(width: size.width, height: size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(alignment: .bottomLeading) { courierChip.padding(10) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Delivery map")
        .accessibilityValue("Courier is \(Int(progress * 100)) percent of the way")
    }

    /// City blocks between the streets, precomputed so the view builder stays simple.
    private func blockRects(in size: CGSize) -> [(id: Int, rect: CGRect, isPark: Bool)] {
        let xs: [CGFloat] = [0] + Self.streetsX + [1]
        let ys: [CGFloat] = [0] + Self.streetsY + [1]
        var result: [(id: Int, rect: CGRect, isPark: Bool)] = []
        for col in 0..<(xs.count - 1) {
            for row in 0..<(ys.count - 1) where !(col == 0 && row == 0) {
                let x: CGFloat = xs[col] * size.width
                let y: CGFloat = ys[row] * size.height
                let w: CGFloat = (xs[col + 1] - xs[col]) * size.width
                let h: CGFloat = (ys[row + 1] - ys[row]) * size.height
                let rect = CGRect(x: x, y: y, width: w, height: h).insetBy(dx: 11, dy: 11)
                if rect.width > 4 && rect.height > 4 {
                    result.append((id: col * 100 + row, rect: rect, isPark: col == 2 && row == 2))
                }
            }
        }
        return result
    }

    private func blocks(in size: CGSize) -> some View {
        ForEach(blockRects(in: size), id: \.id) { block in
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(block.isPark ? park : building)
                .frame(width: block.rect.width, height: block.rect.height)
                .offset(x: block.rect.minX, y: block.rect.minY)
        }
    }

    private func pin(_ symbol: String, at unit: CGPoint, size: CGSize, tint: Color, active: Bool) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tint))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.white, lineWidth: 2))
            .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
            .symbolEffect(.bounce, value: active)
            .scaleEffect(active ? 1.2 : 1)
            .position(x: unit.x * size.width, y: unit.y * size.height)
    }

    private var courierChip: some View {
        HStack(spacing: 8) {
            Text(courierName.split(separator: " ").compactMap(\.first).map(String.init).joined())
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Circle().fill(accent))
            VStack(alignment: .leading, spacing: 0) {
                Text(courierName).font(.caption.weight(.semibold))
                Text(courierDetail).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 5)
        .padding(.trailing, 12)
        .padding(.vertical, 5)
        .background(.regularMaterial, in: Capsule())
    }
}

/// A polyline through unit-space points.
private struct OrderTrackerRouteShape: Shape {
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        Path { p in
            guard let first = points.first else { return }
            p.move(to: CGPoint(x: rect.minX + first.x * rect.width, y: rect.minY + first.y * rect.height))
            for point in points.dropFirst() {
                p.addLine(to: CGPoint(x: rect.minX + point.x * rect.width, y: rect.minY + point.y * rect.height))
            }
        }
    }
}

/// The courier dot. Animatable on `progress`, so every frame it re-trims the
/// route and sits on its end point: it follows corners instead of cutting them.
private struct OrderTrackerCourierMarker: View, Animatable {
    var progress: Double
    let route: Path
    let accent: Color
    let moving: Bool

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let point = route.trimmedPath(from: 0, to: min(max(progress, 0.0001), 1)).currentPoint
            ?? route.boundingRect.origin
        ZStack {
            Circle()
                .fill(accent.opacity(0.22))
                .frame(width: 46, height: 46)
                .phaseAnimator([false, true]) { content, pulse in
                    content.scaleEffect(pulse ? 1.15 : 0.75).opacity(pulse ? 0.4 : 1)
                } animation: { _ in .easeInOut(duration: 0.9) }
            Image(systemName: "scooter")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Circle().fill(accent))
                .overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
                .shadow(color: .black.opacity(0.25), radius: 5, y: 3)
                .symbolEffect(.wiggle, options: .repeat(.continuous), isActive: moving)
        }
        .position(point)
    }
}

// MARK: - Preview

#Preview("Order Tracker") {
    @Previewable @State var status: OrderTrackerStatus = .confirmed
    OrderTrackerView(status: status)
        .task {
            for next in OrderTrackerStatus.allCases.dropFirst() {
                try? await Task.sleep(for: .seconds(1.2))
                status = next
            }
        }
}
