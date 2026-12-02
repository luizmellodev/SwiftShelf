import SwiftUI

// MARK: - Model

/// A product shown in the store grid. Artwork is a gradient tile with an SF Symbol.
public struct FlyToCartProduct: Identifiable, Hashable {
    public let id: String
    public var name: String
    public var subtitle: String
    public var price: Double
    public var systemImage: String
    public var colors: [Color]

    public init(id: String, name: String, subtitle: String, price: Double, systemImage: String, colors: [Color]) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.price = price
        self.systemImage = systemImage
        self.colors = colors.isEmpty ? [.gray, .gray] : colors
    }

    public static let samples: [FlyToCartProduct] = [
        FlyToCartProduct(id: "trail-runner", name: "Trail Runner", subtitle: "Ember · EU 42", price: 129,
                         systemImage: "shoe.fill",
                         colors: [Color(red: 1.0, green: 0.56, blue: 0.27), Color(red: 0.93, green: 0.27, blue: 0.27)]),
        FlyToCartProduct(id: "studio-over-ear", name: "Studio Over-Ear", subtitle: "Graphite", price: 249,
                         systemImage: "headphones",
                         colors: [Color(red: 0.36, green: 0.42, blue: 0.52), Color(red: 0.16, green: 0.19, blue: 0.26)]),
        FlyToCartProduct(id: "instant-camera", name: "Instant Camera", subtitle: "Sage green", price: 89,
                         systemImage: "camera.fill",
                         colors: [Color(red: 0.45, green: 0.72, blue: 0.56), Color(red: 0.2, green: 0.5, blue: 0.42)]),
        FlyToCartProduct(id: "field-watch", name: "Field Watch", subtitle: "Olive canvas strap", price: 189,
                         systemImage: "watch.analog",
                         colors: [Color(red: 0.82, green: 0.68, blue: 0.42), Color(red: 0.55, green: 0.42, blue: 0.24)]),
        FlyToCartProduct(id: "daypack", name: "Daypack 18L", subtitle: "Sand", price: 74,
                         systemImage: "backpack.fill",
                         colors: [Color(red: 0.36, green: 0.62, blue: 0.95), Color(red: 0.2, green: 0.38, blue: 0.86)]),
        FlyToCartProduct(id: "desk-lamp", name: "Desk Lamp", subtitle: "Matte white", price: 59,
                         systemImage: "lamp.desk.fill",
                         colors: [Color(red: 0.98, green: 0.78, blue: 0.3), Color(red: 0.95, green: 0.55, blue: 0.2)])
    ]
}

/// A programmatic "add to cart" request. Change `token` to fire the same product again.
public struct FlyToCartRequest: Equatable {
    public let productID: FlyToCartProduct.ID
    public let token: Int

    public init(productID: FlyToCartProduct.ID, token: Int = 0) {
        self.productID = productID
        self.token = token
    }
}

// MARK: - Fly To Cart Store

/// A product grid with a cart button in the top bar.
///
/// Tapping a card's add button measures the artwork and the cart icon in a
/// shared coordinate space, then flies a copy of the artwork along a quadratic
/// bezier arc, shrinking and tilting as it goes. When it lands the bag bounces,
/// the badge rolls up with `numericText` and a haptic fires.
public struct FlyToCartStore: View {
    let title: String
    let eyebrow: String
    let products: [FlyToCartProduct]
    @Binding var cartCount: Int
    var request: FlyToCartRequest?
    var accent: Color
    var currencyCode: String
    let onAdd: (FlyToCartProduct) -> Void
    let onCartTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var artworkFrames: [FlyToCartProduct.ID: CGRect] = [:]
    @State private var cartFrame: CGRect = .zero
    @State private var flights: [FlyToCartFlight] = []
    @State private var landings = 0
    @State private var taps = 0
    @State private var justAdded: Set<FlyToCartProduct.ID> = []

    private let space = "FlyToCartStoreSpace"

    public init(
        title: String = "Shop",
        eyebrow: String = "New arrivals",
        products: [FlyToCartProduct] = FlyToCartProduct.samples,
        cartCount: Binding<Int>,
        request: FlyToCartRequest? = nil,
        accent: Color = Color(red: 0.95, green: 0.3, blue: 0.27),
        currencyCode: String = "USD",
        onAdd: @escaping (FlyToCartProduct) -> Void = { _ in },
        onCartTap: @escaping () -> Void = {}
    ) {
        self.title = title
        self.eyebrow = eyebrow
        self.products = products
        self._cartCount = cartCount
        self.request = request
        self.accent = accent
        self.currencyCode = currencyCode
        self.onAdd = onAdd
        self.onCartTap = onCartTap
    }

    public var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                    ForEach(products) { card($0) }
                }
                .padding(16)
            }
        }
        .background(Color(.systemGroupedBackground))
        .coordinateSpace(.named(space))
        // Flights live above everything, in the same coordinate space the frames were measured in.
        .overlay(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                ForEach(flights) { flight in
                    FlyToCartFlightView(flight: flight) { land(flight) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .allowsHitTesting(false)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.9), trigger: landings)
        .onChange(of: request) { _, new in
            guard let new, let product = products.first(where: { $0.id == new.productID }) else { return }
            add(product)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(eyebrow)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.largeTitle.bold())
            }
            Spacer()
            cartButton
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var cartButton: some View {
        Button(action: onCartTap) {
            Image(systemName: "bag.fill")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(.primary)
                .symbolEffect(.bounce.down, value: landings)
                .frame(width: 46, height: 46)
                .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { cartFrame = $0 }
                .overlay(alignment: .topTrailing) { badge }
        }
        .buttonStyle(.plain)
        // Squash-and-stretch when an item lands.
        .keyframeAnimator(initialValue: CGFloat(1), trigger: landings) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(0.84, duration: 0.09, spring: .snappy)
                SpringKeyframe(1.16, duration: 0.16, spring: .snappy)
                SpringKeyframe(1.0, duration: 0.45, spring: .bouncy)
            }
        }
        .accessibilityLabel("Cart")
        .accessibilityValue(cartCount == 1 ? "1 item" : "\(cartCount) items")
    }

    @ViewBuilder
    private var badge: some View {
        if cartCount > 0 {
            Text("\(cartCount)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(cartCount)))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .frame(minWidth: 21, minHeight: 21)
                .background(Capsule().fill(accent))
                .overlay(Capsule().strokeBorder(Color(.systemGroupedBackground), lineWidth: 2))
                .offset(x: 6, y: -4)
                .transition(.scale(scale: 0.3).combined(with: .opacity))
                .animation(.spring(response: 0.35, dampingFraction: 0.6), value: cartCount)
        }
    }

    // MARK: Card

    private func card(_ product: FlyToCartProduct) -> some View {
        let added = justAdded.contains(product.id)
        return VStack(alignment: .leading, spacing: 10) {
            FlyToCartArtwork(product: product)
                .aspectRatio(1, contentMode: .fit)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { artworkFrames[product.id] = $0 }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(product.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(product.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            HStack {
                Text(product.price, format: .currency(code: currencyCode).precision(.fractionLength(0)))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                Spacer()
                Button { add(product) } label: {
                    Image(systemName: added ? "checkmark" : "plus")
                        .font(.system(size: 14, weight: .heavy))
                        .contentTransition(.symbolEffect(.replace))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(added ? Color.green : accent))
                }
                .buttonStyle(FlyToCartPressStyle())
                .accessibilityLabel("Add \(product.name) to cart")
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: added)
    }

    // MARK: Logic

    private func add(_ product: FlyToCartProduct) {
        taps += 1
        justAdded.insert(product.id)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.3))
            justAdded.remove(product.id)
        }

        guard !reduceMotion, let from = artworkFrames[product.id], cartFrame != .zero else {
            land(nil, product: product)
            return
        }
        flights.append(FlyToCartFlight(product: product, from: from, to: cartFrame))
    }

    private func land(_ flight: FlyToCartFlight) {
        land(flight, product: flight.product)
    }

    private func land(_ flight: FlyToCartFlight?, product: FlyToCartProduct) {
        if let flight { flights.removeAll { $0.id == flight.id } }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { cartCount += 1 }
        landings += 1
        onAdd(product)
    }
}

// MARK: - Pieces

private struct FlyToCartArtwork: View {
    let product: FlyToCartProduct

    var body: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(LinearGradient(colors: product.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                GeometryReader { geo in
                    ZStack {
                        // Soft highlight so the tile reads as a lit product shot.
                        Circle()
                            .fill(.white.opacity(0.22))
                            .frame(width: geo.size.width * 0.72)
                            .blur(radius: geo.size.width * 0.12)
                            .offset(x: -geo.size.width * 0.12, y: -geo.size.height * 0.14)
                        Image(systemName: product.systemImage)
                            .font(.system(size: geo.size.width * 0.38, weight: .semibold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.2), radius: geo.size.width * 0.05, y: geo.size.width * 0.04)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct FlyToCartFlight: Identifiable {
    let id = UUID()
    let product: FlyToCartProduct
    let from: CGRect
    let to: CGRect
}

/// The flying copy. Drives a single 0→1 progress; the arc effect turns it into
/// position, scale, tilt and fade.
private struct FlyToCartFlightView: View {
    let flight: FlyToCartFlight
    let onLand: () -> Void

    @State private var progress: CGFloat = 0

    var body: some View {
        FlyToCartArtwork(product: flight.product)
            .frame(width: flight.from.width, height: flight.from.height)
            .shadow(color: .black.opacity(0.22), radius: 14, y: 10)
            .modifier(FlyToCartArcEffect(progress: progress, from: flight.from, to: flight.to))
            .onAppear {
                withAnimation(.timingCurve(0.42, 0, 0.3, 1, duration: 0.78)) {
                    progress = 1
                } completion: {
                    onLand()
                }
            }
    }
}

/// Places content on a quadratic bezier from the source frame's centre to the
/// target's, with a control point lifted above both so the copy rises, then
/// drops into the cart.
private struct FlyToCartArcEffect: ViewModifier, Animatable {
    var progress: CGFloat
    let from: CGRect
    let to: CGRect

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let t = progress
        let u = 1 - t
        let start = CGPoint(x: from.midX, y: from.midY)
        let end = CGPoint(x: to.midX, y: to.midY)
        let control = CGPoint(x: start.x + (end.x - start.x) * 0.25, y: min(start.y, end.y) - 160)
        let x = u * u * start.x + 2 * u * t * control.x + t * t * end.x
        let y = u * u * start.y + 2 * u * t * control.y + t * t * end.y

        // Lift slightly at take-off, then shrink to about half the icon.
        let endScale = max(to.width * 0.5 / max(from.width, 1), 0.05)
        let pop = t < 0.2 ? 1 + 0.08 * sin(t / 0.2 * .pi) : 1
        let scale = (1 + (endScale - 1) * t * t) * pop

        return content
            .scaleEffect(scale)
            .rotationEffect(.degrees(-16 * sin(Double(t) * .pi)))
            .opacity(t > 0.88 ? Double((1 - t) / 0.12) : 1)
            .position(x: x, y: y)
    }
}

private struct FlyToCartPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Preview

#Preview("Fly To Cart") {
    @Previewable @State var count = 2
    FlyToCartStore(cartCount: $count)
}
