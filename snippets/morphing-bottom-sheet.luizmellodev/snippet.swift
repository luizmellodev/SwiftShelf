import SwiftUI

// MARK: - Model

/// The three resting heights of a `MorphingBottomSheet`.
public enum MorphingBottomSheetDetent: Int, CaseIterable, Hashable {
    case peek, half, full
}

/// A place shown in the sample sheet content.
public struct MorphingBottomSheetPlace: Identifiable, Hashable {
    public let id: String
    let name: String
    let category: String
    let systemImage: String
    let tint: Color
    let rating: Double
    let walkMinutes: Int
    let isOpen: Bool
    /// Pin position on the sample map, in unit coordinates.
    let pin: UnitPoint

    public init(name: String, category: String, systemImage: String, tint: Color, rating: Double, walkMinutes: Int, isOpen: Bool = true, pin: UnitPoint) {
        self.id = name
        self.name = name
        self.category = category
        self.systemImage = systemImage
        self.tint = tint
        self.rating = rating
        self.walkMinutes = walkMinutes
        self.isOpen = isOpen
        self.pin = pin
    }

    public static let samples: [MorphingBottomSheetPlace] = [
        .init(name: "Bluebird Coffee", category: "Coffee", systemImage: "cup.and.saucer.fill", tint: .brown, rating: 4.8, walkMinutes: 3, pin: UnitPoint(x: 0.32, y: 0.24)),
        .init(name: "Golden Hour Bakery", category: "Bakery", systemImage: "birthday.cake.fill", tint: .orange, rating: 4.7, walkMinutes: 6, pin: UnitPoint(x: 0.7, y: 0.18)),
        .init(name: "Harbor Books", category: "Bookstore", systemImage: "books.vertical.fill", tint: .indigo, rating: 4.9, walkMinutes: 8, pin: UnitPoint(x: 0.58, y: 0.36)),
        .init(name: "Fern & Stone", category: "Plants", systemImage: "leaf.fill", tint: .green, rating: 4.6, walkMinutes: 11, isOpen: false, pin: UnitPoint(x: 0.18, y: 0.42)),
        .init(name: "Night Market Ramen", category: "Ramen", systemImage: "fork.knife", tint: .red, rating: 4.5, walkMinutes: 12, pin: UnitPoint(x: 0.82, y: 0.44)),
        .init(name: "Tidewater Records", category: "Music", systemImage: "opticaldisc.fill", tint: .teal, rating: 4.7, walkMinutes: 14, pin: UnitPoint(x: 0.45, y: 0.12)),
    ]
}

// MARK: - Sheet

/// A custom draggable sheet (not `.presentationDetents`) with three snap
/// heights: peek, half and full. Release velocity is projected forward, so a
/// flick carries the sheet to the next height even from a short drag, and the
/// spring starts at the finger's speed. The content morphs as it crosses each
/// height — `content` is called with the detent nearest the live height, so
/// the layout changes mid-drag rather than only on release.
public struct MorphingBottomSheet<Background: View, Content: View>: View {
    @Binding var detent: MorphingBottomSheetDetent
    var peekHeight: CGFloat
    var halfFraction: CGFloat
    let background: Background
    let content: (MorphingBottomSheetDetent) -> Content

    /// The detent the sheet is resting at (or springing to).
    @State private var resting: MorphingBottomSheetDetent
    @State private var translation: CGFloat = 0
    @State private var isDragging = false

    private let cornerRadius: CGFloat = 28

    public init(
        detent: Binding<MorphingBottomSheetDetent>,
        peekHeight: CGFloat = 112,
        halfFraction: CGFloat = 0.48,
        @ViewBuilder background: () -> Background,
        @ViewBuilder content: @escaping (MorphingBottomSheetDetent) -> Content
    ) {
        self._detent = detent
        self.peekHeight = peekHeight
        self.halfFraction = halfFraction
        self.background = background()
        self.content = content
        self._resting = State(initialValue: detent.wrappedValue)
    }

    public var body: some View {
        GeometryReader { geo in
            let heights = snapHeights(in: geo)
            let live = liveHeight(heights)
            let layout = nearest(to: live, heights)
            let fullProgress = max(0, min(1, (live - heights[.half]!) / (heights[.full]! - heights[.half]!)))

            ZStack(alignment: .bottom) {
                background
                    .overlay { Color.black.opacity(0.35 * fullProgress).allowsHitTesting(false) }
                    .ignoresSafeArea()

                sheet(layout: layout, bottomInset: geo.safeAreaInsets.bottom, heights: heights)
                    .frame(height: live)
                    .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .onChange(of: detent) { _, new in
            guard new != resting else { return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { resting = new }
        }
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.65), trigger: resting)
    }

    // MARK: Sheet

    private func sheet(layout: MorphingBottomSheetDetent, bottomInset: CGFloat, heights: [MorphingBottomSheetDetent: CGFloat]) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: cornerRadius, topTrailingRadius: cornerRadius, style: .continuous)

        return VStack(spacing: 0) {
            // Grabber: always draggable, even when the full layout scrolls.
            Capsule()
                .fill(.secondary.opacity(0.5))
                .frame(width: 38, height: 5)
                .padding(.top, 8)
                .padding(.bottom, 10)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .gesture(drag(heights))
                .accessibilityElement()
                .accessibilityLabel("Sheet")
                .accessibilityValue(label(for: resting))
                .accessibilityHint("Swipe up or down to resize")
                .accessibilityAdjustableAction { direction in
                    let step = direction == .increment ? 1 : -1
                    if let next = MorphingBottomSheetDetent(rawValue: resting.rawValue + step) { snap(to: next, velocity: 0, distance: 1) }
                }

            ZStack(alignment: .top) {
                content(layout)
                    .id(layout)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .offset(y: 16)).combined(with: .scale(scale: 0.98, anchor: .top)),
                        removal: .opacity.combined(with: .scale(scale: 0.98, anchor: .top))
                    ))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.bottom, bottomInset)
            .animation(.smooth(duration: 0.32), value: layout)
            // In peek/half the whole sheet drags; at full, let the list scroll.
            .gesture(drag(heights), including: layout == .full && !isDragging ? .subviews : .all)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.regularMaterial, in: shape)
        .clipShape(shape)
        .overlay { shape.strokeBorder(.white.opacity(0.12), lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.18), radius: 20, y: -4)
    }

    // MARK: Gesture

    private func drag(_ heights: [MorphingBottomSheetDetent: CGFloat]) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in
                isDragging = true
                translation = value.translation.height
            }
            .onEnded { value in
                isDragging = false
                let current = liveHeight(heights)
                // Project 0.22s ahead at the release velocity (points/second, down = positive).
                let projected = current - value.velocity.height * 0.22
                let target = nearest(to: projected, heights)
                let distance = heights[target]! - current
                snap(to: target, velocity: -value.velocity.height, distance: distance)
            }
    }

    private func snap(to target: MorphingBottomSheetDetent, velocity: CGFloat, distance: CGFloat) {
        // Spring initial velocity is expressed relative to the distance left to travel.
        let relative = abs(distance) > 1 ? max(-12, min(12, velocity / distance)) : 0
        withAnimation(.interpolatingSpring(stiffness: 240, damping: 28, initialVelocity: relative)) {
            resting = target
            translation = 0
        }
        detent = target
    }

    // MARK: Geometry

    private func snapHeights(in geo: GeometryProxy) -> [MorphingBottomSheetDetent: CGFloat] {
        let total = geo.size.height + geo.safeAreaInsets.bottom
        return [
            .peek: peekHeight + geo.safeAreaInsets.bottom,
            .half: max(total * halfFraction, peekHeight + 140),
            .full: total - 6,
        ]
    }

    /// Resting height minus the drag, with rubber-banding past the ends.
    private func liveHeight(_ heights: [MorphingBottomSheetDetent: CGFloat]) -> CGFloat {
        let raw = heights[resting]! - translation
        let low = heights[.peek]!, high = heights[.full]!
        if raw > high { return high + rubberBand(raw - high) }
        if raw < low { return low - rubberBand(low - raw) }
        return raw
    }

    private func rubberBand(_ overshoot: CGFloat) -> CGFloat {
        let limit: CGFloat = 60
        return limit * (1 - 1 / (overshoot / limit * 0.55 + 1))
    }

    private func nearest(to height: CGFloat, _ heights: [MorphingBottomSheetDetent: CGFloat]) -> MorphingBottomSheetDetent {
        MorphingBottomSheetDetent.allCases.min { abs(heights[$0]! - height) < abs(heights[$1]! - height) } ?? .peek
    }

    private func label(for detent: MorphingBottomSheetDetent) -> String {
        switch detent {
        case .peek: "Collapsed"
        case .half: "Half height"
        case .full: "Expanded"
        }
    }
}

// MARK: - Sample content

/// Sample "nearby places" content that morphs per height: a compact row at
/// peek, swipeable cards at half, a full list with a header at full.
public struct MorphingBottomSheetPlacesContent: View {
    let places: [MorphingBottomSheetPlace]
    let detent: MorphingBottomSheetDetent

    public init(places: [MorphingBottomSheetPlace] = MorphingBottomSheetPlace.samples, detent: MorphingBottomSheetDetent) {
        self.places = places
        self.detent = detent
    }

    public var body: some View {
        switch detent {
        case .peek: peek
        case .half: half
        case .full: full
        }
    }

    private var top: MorphingBottomSheetPlace { places[0] }

    private var peek: some View {
        HStack(spacing: 12) {
            MorphingBottomSheetBadge(place: top, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(places.count) places nearby").font(.headline)
                Text("Closest: \(top.name) · \(top.walkMinutes) min walk")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.up")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
    }

    private var half: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Nearby").font(.title2.bold())
                Spacer()
                Text("Open now").font(.subheadline.weight(.medium)).foregroundStyle(.green)
            }
            .padding(.horizontal, 20)

            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(places) { place in card(place) }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func card(_ place: MorphingBottomSheetPlace) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(LinearGradient(colors: [place.tint.opacity(0.9), place.tint.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(height: 104)
                .overlay {
                    Image(systemName: place.systemImage)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                }
            VStack(alignment: .leading, spacing: 3) {
                Text(place.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                HStack(spacing: 4) {
                    Image(systemName: "star.fill").foregroundStyle(.yellow)
                    Text(place.rating, format: .number.precision(.fractionLength(1)))
                    Text("· \(place.walkMinutes) min")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(width: 168)
        .background(Color(.systemBackground).opacity(0.7), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var full: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Places near you").font(.largeTitle.bold())
                HStack(spacing: 8) {
                    ForEach(["Open now", "Top rated", "Under 10 min"], id: \.self) { chip in
                        Text(chip)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color(.tertiarySystemFill), in: Capsule())
                    }
                }
            }
            .padding(.horizontal, 20)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(places) { place in
                        HStack(spacing: 14) {
                            MorphingBottomSheetBadge(place: place, size: 46)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(place.name).font(.body.weight(.semibold))
                                Text("\(place.category) · \(place.walkMinutes) min walk")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 3) {
                                Label {
                                    Text(place.rating, format: .number.precision(.fractionLength(1)))
                                } icon: {
                                    Image(systemName: "star.fill").foregroundStyle(.yellow)
                                }
                                .font(.subheadline.weight(.medium))
                                Text(place.isOpen ? "Open" : "Closed")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(place.isOpen ? .green : .secondary)
                            }
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 20)
                        .accessibilityElement(children: .combine)
                        Divider().padding(.leading, 80)
                    }
                }
            }
        }
    }
}

struct MorphingBottomSheetBadge: View {
    let place: MorphingBottomSheetPlace
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(place.tint.gradient)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: place.systemImage)
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(.white)
            }
    }
}

// MARK: - Sample map

/// A stylized city map drawn with shapes: blocks, a park, a river, streets and pins.
public struct MorphingBottomSheetMapBackground: View {
    var places: [MorphingBottomSheetPlace]
    @Environment(\.colorScheme) private var scheme

    public init(places: [MorphingBottomSheetPlace] = MorphingBottomSheetPlace.samples) {
        self.places = places
    }

    public var body: some View {
        let dark = scheme == .dark
        let land = dark ? Color(red: 0.13, green: 0.14, blue: 0.16) : Color(red: 0.95, green: 0.94, blue: 0.91)
        let block = dark ? Color(red: 0.18, green: 0.19, blue: 0.22) : Color(red: 0.89, green: 0.88, blue: 0.85)
        let park = dark ? Color(red: 0.14, green: 0.25, blue: 0.18) : Color(red: 0.76, green: 0.89, blue: 0.72)
        let water = dark ? Color(red: 0.1, green: 0.2, blue: 0.32) : Color(red: 0.67, green: 0.82, blue: 0.95)
        let road = dark ? Color(red: 0.28, green: 0.29, blue: 0.33) : .white

        GeometryReader { geo in
            let size = geo.size
            ZStack {
                Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(land))

                    // City blocks on a grid.
                    let step: CGFloat = 74
                    for col in stride(from: CGFloat(-20), to: size.width, by: step) {
                        for row in stride(from: CGFloat(-10), to: size.height, by: step) {
                            let rect = CGRect(x: col + 8, y: row + 8, width: step - 16, height: step - 16)
                            context.fill(Path(roundedRect: rect, cornerRadius: 6), with: .color(block))
                        }
                    }

                    // Park.
                    let parkRect = CGRect(x: size.width * 0.08, y: size.height * 0.3, width: size.width * 0.3, height: size.height * 0.2)
                    context.fill(Path(roundedRect: parkRect, cornerRadius: 18), with: .color(park))

                    // River.
                    var river = Path()
                    river.move(to: CGPoint(x: -20, y: size.height * 0.62))
                    river.addCurve(
                        to: CGPoint(x: size.width + 20, y: size.height * 0.5),
                        control1: CGPoint(x: size.width * 0.35, y: size.height * 0.75),
                        control2: CGPoint(x: size.width * 0.6, y: size.height * 0.38)
                    )
                    context.stroke(river, with: .color(water), style: StrokeStyle(lineWidth: 46, lineCap: .round))

                    // Streets.
                    for col in stride(from: CGFloat(-20), to: size.width, by: step) {
                        context.fill(Path(CGRect(x: col - 4, y: 0, width: 8, height: size.height)), with: .color(road))
                    }
                    for row in stride(from: CGFloat(-10), to: size.height, by: step) {
                        context.fill(Path(CGRect(x: 0, y: row - 4, width: size.width, height: 8)), with: .color(road))
                    }

                    // An avenue cutting across.
                    var avenue = Path()
                    avenue.move(to: CGPoint(x: 0, y: size.height * 0.05))
                    avenue.addLine(to: CGPoint(x: size.width, y: size.height * 0.48))
                    context.stroke(avenue, with: .color(Color.yellow.opacity(dark ? 0.35 : 0.55)), lineWidth: 12)
                }

                ForEach(places) { place in
                    MorphingBottomSheetPin(place: place)
                        .position(x: place.pin.x * size.width, y: place.pin.y * size.height)
                }

                // "You are here"
                Circle()
                    .fill(.blue)
                    .frame(width: 18, height: 18)
                    .overlay { Circle().stroke(.white, lineWidth: 3) }
                    .background { Circle().fill(.blue.opacity(0.18)).frame(width: 70, height: 70) }
                    .position(x: size.width * 0.48, y: size.height * 0.27)
                    .accessibilityLabel("Your location")
            }
        }
        .accessibilityElement(children: .contain)
    }
}

struct MorphingBottomSheetPin: View {
    let place: MorphingBottomSheetPlace

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: place.systemImage)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(place.tint.gradient, in: Circle())
                .overlay { Circle().stroke(.white, lineWidth: 2) }
            Image(systemName: "triangle.fill")
                .font(.system(size: 9))
                .foregroundStyle(.white)
                .rotationEffect(.degrees(180))
                .offset(y: -3)
        }
        .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
        .accessibilityElement()
        .accessibilityLabel(place.name)
    }
}

// MARK: - Preview

#Preview("Morphing Bottom Sheet") {
    @Previewable @State var detent: MorphingBottomSheetDetent = .peek
    MorphingBottomSheet(detent: $detent) {
        MorphingBottomSheetMapBackground()
    } content: { detent in
        MorphingBottomSheetPlacesContent(detent: detent)
    }
}
