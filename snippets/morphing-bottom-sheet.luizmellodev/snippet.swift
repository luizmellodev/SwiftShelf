import SwiftUI
import MapKit

// MARK: - Model

/// The three resting heights, mirroring Apple Maps: a compact search bar,
/// a medium list and a large, scrollable detail view.
public enum MorphingBottomSheetDetent: Int, CaseIterable, Hashable {
    case compact, medium, large
}

/// A place pinned on the map and listed in the sheet.
public struct MorphingBottomSheetPlace: Identifiable, Hashable {
    public let id: String
    public let name: String
    /// Filter group shown as a chip in the compact layout, e.g. "Coffee".
    public let category: String
    public let subtitle: String
    public let neighborhood: String
    public let address: String
    public let hours: String
    public let systemImage: String
    public let tint: Color
    public let rating: Double
    public let reviewCount: Int
    public let walkMinutes: Int
    public let isOpen: Bool
    public let latitude: Double
    public let longitude: Double

    public init(
        name: String, category: String, subtitle: String, neighborhood: String, address: String,
        hours: String, systemImage: String, tint: Color, rating: Double, reviewCount: Int,
        walkMinutes: Int, isOpen: Bool = true, latitude: Double, longitude: Double
    ) {
        self.id = name
        self.name = name
        self.category = category
        self.subtitle = subtitle
        self.neighborhood = neighborhood
        self.address = address
        self.hours = hours
        self.systemImage = systemImage
        self.tint = tint
        self.rating = rating
        self.reviewCount = reviewCount
        self.walkMinutes = walkMinutes
        self.isOpen = isOpen
        self.latitude = latitude
        self.longitude = longitude
    }

    public var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Real places around Chiado, Lisbon, sorted by walk time from Praça Luís de Camões.
    public static let samples: [MorphingBottomSheetPlace] = [
        .init(name: "Manteigaria", category: "Food", subtitle: "Pastéis de nata", neighborhood: "Chiado",
              address: "Rua do Loreto 2", hours: "Until 00:00", systemImage: "birthday.cake.fill", tint: .orange,
              rating: 4.8, reviewCount: 9_412, walkMinutes: 1, latitude: 38.7105, longitude: -9.1440),
        .init(name: "Livraria Bertrand", category: "Books", subtitle: "Bookshop since 1732", neighborhood: "Chiado",
              address: "Rua Garrett 73", hours: "Until 22:00", systemImage: "books.vertical.fill", tint: .indigo,
              rating: 4.6, reviewCount: 3_208, walkMinutes: 2, latitude: 38.7110, longitude: -9.1418),
        .init(name: "Miradouro de Santa Catarina", category: "Sights", subtitle: "Viewpoint", neighborhood: "Santa Catarina",
              address: "Rua de Santa Catarina", hours: "Open 24 hours", systemImage: "binoculars.fill", tint: .teal,
              rating: 4.5, reviewCount: 12_870, walkMinutes: 5, latitude: 38.7095, longitude: -9.1475),
        .init(name: "Time Out Market", category: "Food", subtitle: "Food hall", neighborhood: "Cais do Sodré",
              address: "Av. 24 de Julho 49", hours: "Until 00:00", systemImage: "fork.knife", tint: .red,
              rating: 4.5, reviewCount: 61_350, walkMinutes: 8, latitude: 38.7069, longitude: -9.1459),
        .init(name: "Fábrica Coffee Roasters", category: "Coffee", subtitle: "Specialty coffee", neighborhood: "Baixa",
              address: "R. das Portas de Santo Antão 136", hours: "Closes 19:00", systemImage: "cup.and.saucer.fill", tint: .brown,
              rating: 4.7, reviewCount: 1_240, walkMinutes: 10, latitude: 38.7175, longitude: -9.1408),
        .init(name: "Castelo de São Jorge", category: "Sights", subtitle: "Moorish castle", neighborhood: "Alfama",
              address: "R. de Santa Cruz do Castelo", hours: "Opens 09:00", systemImage: "building.columns.fill", tint: .green,
              rating: 4.6, reviewCount: 98_120, walkMinutes: 18, isOpen: false, latitude: 38.7139, longitude: -9.1335),
    ]
}

/// A filter chip derived from the places' categories.
struct MorphingBottomSheetCategory: Hashable {
    let name: String
    let systemImage: String
    let tint: Color
}

// MARK: - Sheet

/// An Apple Maps style screen: a real MapKit `Map` with a custom bottom sheet
/// that snaps between compact, medium and large heights.
///
/// The sheet is custom (not `.presentationDetents`) so it lives inside the
/// screen and the content can morph *mid-drag*: the layout is picked from the
/// detent nearest the live height, so it changes as the finger crosses a
/// threshold, not only on release. Release velocity is projected forward so a
/// flick carries the sheet to the next height. On iOS 26 the sheet floats with
/// Liquid Glass at the smaller heights and settles edge-to-edge and opaque at
/// large, like the system sheet.
public struct MorphingBottomSheet: View {
    @Binding private var detent: MorphingBottomSheetDetent
    @Binding private var selection: MorphingBottomSheetPlace.ID?
    private let places: [MorphingBottomSheetPlace]
    private let title: String
    private let region: MKCoordinateRegion
    private let userCoordinate: CLLocationCoordinate2D?
    private let onSelect: (MorphingBottomSheetPlace) -> Void

    /// The detent the sheet is resting at (or springing to).
    @State private var resting: MorphingBottomSheetDetent
    @State private var translation: CGFloat = 0
    @State private var isDragging = false
    @State private var camera: MapCameraPosition
    @State private var category: String?
    @State private var query = ""
    @State private var isSatellite = false
    @FocusState private var searchFocused: Bool
    @Namespace private var mapScope

    /// Height of the compact layout above the bottom safe area.
    private let compactHeight: CGFloat = 118

    public init(
        places: [MorphingBottomSheetPlace] = MorphingBottomSheetPlace.samples,
        detent: Binding<MorphingBottomSheetDetent>,
        selection: Binding<MorphingBottomSheetPlace.ID?>,
        title: String = "Chiado, Lisbon",
        region: MKCoordinateRegion = MorphingBottomSheet.lisbon,
        userCoordinate: CLLocationCoordinate2D? = MorphingBottomSheet.camoes,
        onSelect: @escaping (MorphingBottomSheetPlace) -> Void = { _ in }
    ) {
        self._detent = detent
        self._selection = selection
        self.places = places
        self.title = title
        self.region = region
        self.userCoordinate = userCoordinate
        self.onSelect = onSelect
        self._resting = State(initialValue: detent.wrappedValue)
        self._camera = State(initialValue: .region(region))
    }

    /// Central Lisbon, from Bairro Alto to the castle.
    public static let lisbon = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 38.7112, longitude: -9.1418),
        span: MKCoordinateSpan(latitudeDelta: 0.017, longitudeDelta: 0.017)
    )

    /// Praça Luís de Camões, used as the sample "you are here".
    public static let camoes = CLLocationCoordinate2D(latitude: 38.7106, longitude: -9.1433)

    public var body: some View {
        GeometryReader { geo in
            let heights = snapHeights(in: geo)
            let live = liveHeight(heights)
            let layout = nearest(to: live, heights)
            let expand = max(0, min(1, (live - heights[.medium]!) / (heights[.large]! - heights[.medium]!)))

            ZStack(alignment: .bottom) {
                map(bottomPadding: min(heights[resting]!, heights[.medium]!))

                sheet(layout: layout, expand: expand, bottomInset: geo.safeAreaInsets.bottom, heights: heights)
                    .frame(height: live)
            }
            .overlay(alignment: .topTrailing) {
                mapButtons
                    .padding(.top, 8)
                    .padding(.trailing, 12)
                    .opacity(1 - expand)
                    .allowsHitTesting(expand < 0.5)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .mapScope(mapScope)
        .onChange(of: detent) { _, new in
            guard new != resting else { return }
            if new != .large { searchFocused = false }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { resting = new }
        }
        .onChange(of: selection) { _, id in handleSelection(id) }
        .onChange(of: searchFocused) { _, focused in
            if focused && resting != .large { snap(to: .large, velocity: 0, distance: 1) }
        }
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.6), trigger: resting)
        .sensoryFeedback(.selection, trigger: selection)
        .sensoryFeedback(.selection, trigger: category)
    }

    // MARK: Map

    private var visiblePlaces: [MorphingBottomSheetPlace] {
        places.filter { place in
            (category == nil || place.category == category)
                && (query.isEmpty
                    || place.name.localizedCaseInsensitiveContains(query)
                    || place.subtitle.localizedCaseInsensitiveContains(query)
                    || place.category.localizedCaseInsensitiveContains(query))
        }
    }

    private var mapStyle: MapStyle {
        let hidden = PointOfInterestCategories.excluding([.cafe, .restaurant, .bakery])
        return isSatellite
            ? MapStyle.hybrid(elevation: .realistic, pointsOfInterest: hidden)
            : MapStyle.standard(elevation: .realistic, pointsOfInterest: hidden)
    }

    private func map(bottomPadding: CGFloat) -> some View {
        Map(position: $camera, selection: $selection, scope: mapScope) {
            ForEach(visiblePlaces) { place in
                Marker(place.name, systemImage: place.systemImage, coordinate: place.coordinate)
                    .tint(place.tint)
                    .tag(place.id)
            }
            if let userCoordinate {
                Annotation("My Location", coordinate: userCoordinate, anchor: .center) {
                    MorphingBottomSheetUserDot()
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(mapStyle)
        .mapControls { MapScaleView() }
        // Keeps the camera centered in the part of the map the sheet doesn't cover.
        .safeAreaPadding(.bottom, bottomPadding)
        .ignoresSafeArea()
    }

    /// Floating map buttons, like Apple Maps' top-trailing control stack.
    private var mapButtons: some View {
        VStack(spacing: 10) {
            VStack(spacing: 0) {
                MorphingBottomSheetMapButton(
                    systemImage: isSatellite ? "map.fill" : "globe.europe.africa.fill",
                    label: isSatellite ? "Show standard map" : "Show satellite map"
                ) {
                    withAnimation(.smooth) { isSatellite.toggle() }
                }
                Divider().frame(width: 28)
                MorphingBottomSheetMapButton(systemImage: "location.fill", label: "Show my area", tint: .blue) {
                    selection = nil
                    withAnimation(.smooth(duration: 0.8)) { camera = .region(region) }
                }
            }
            .modifier(MorphingBottomSheetGlass(shape: RoundedRectangle(cornerRadius: 22, style: .continuous)))

            MapCompass(scope: mapScope)
        }
    }

    private func handleSelection(_ id: MorphingBottomSheetPlace.ID?) {
        guard let id, let place = places.first(where: { $0.id == id }) else { return }
        searchFocused = false
        withAnimation(.smooth(duration: 0.9)) {
            camera = .region(MKCoordinateRegion(
                center: place.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.0065, longitudeDelta: 0.0065)
            ))
        }
        // Settle at medium so the selected pin and its row are both visible.
        if resting != .medium { snap(to: .medium, velocity: 0, distance: 1) }
        onSelect(place)
    }

    // MARK: Sheet chrome

    /// iOS 26 sheets float inset from the screen edges at smaller heights.
    private static var isFloating: Bool {
        if #available(iOS 26.0, *) { return true } else { return false }
    }

    private func sheet(layout: MorphingBottomSheetDetent, expand: CGFloat, bottomInset: CGFloat, heights: [MorphingBottomSheetDetent: CGFloat]) -> some View {
        let floating = Self.isFloating
        let gap: CGFloat = floating ? 8 * (1 - expand) : 0
        let radius: CGFloat = floating ? 36 : 14
        let bottomRadius: CGFloat = floating ? radius : 0
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: radius, bottomLeadingRadius: bottomRadius,
            bottomTrailingRadius: bottomRadius, topTrailingRadius: radius, style: .continuous
        )

        return VStack(spacing: 0) {
            header(heights)
                .contentShape(Rectangle())
                .gesture(drag(heights))

            morphingContent(layout)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .clipped()
                .animation(.smooth(duration: 0.38), value: layout)
                // Compact/medium: the whole sheet drags. Large: let the cards scroll.
                .gesture(drag(heights), including: layout == .large && !isDragging ? .subviews : .all)
        }
        .padding(.bottom, max(bottomInset - gap, 8))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background { MorphingBottomSheetSurface(shape: shape, opacity: expand) }
        .clipShape(shape)
        .shadow(color: .black.opacity(0.14), radius: 18, y: 2)
        .padding(.horizontal, gap)
        .padding(.bottom, gap)
    }

    private func header(_ heights: [MorphingBottomSheetDetent: CGFloat]) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(.secondary.opacity(0.45))
                .frame(width: 36, height: 5)
                .padding(.top, 6)
                .padding(.bottom, 9)
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel("Sheet")
                .accessibilityValue(label(for: resting))
                .accessibilityHint("Swipe up or down to resize")
                .accessibilityAdjustableAction { direction in
                    let step = direction == .increment ? 1 : -1
                    if let next = MorphingBottomSheetDetent(rawValue: resting.rawValue + step) {
                        snap(to: next, velocity: 0, distance: 1)
                    }
                }

            searchField
                .padding(.horizontal, 16)
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search Maps", text: $query)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if query.isEmpty {
                Image(systemName: "mic.fill")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            } else {
                Button("Clear search", systemImage: "xmark.circle.fill") {
                    withAnimation(.snappy) { query = "" }
                }
                .labelStyle(.iconOnly)
                .foregroundStyle(.secondary)
            }
        }
        .font(.body)
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(Color(.tertiarySystemFill), in: Capsule())
    }

    // MARK: Morphing content

    @ViewBuilder
    private func morphingContent(_ layout: MorphingBottomSheetDetent) -> some View {
        ZStack(alignment: .top) {
            switch layout {
            case .compact: compactLayout.transition(MorphingBottomSheetMorph())
            case .medium: mediumLayout.transition(MorphingBottomSheetMorph())
            case .large: largeLayout.transition(MorphingBottomSheetMorph())
            }
        }
    }

    private var categories: [MorphingBottomSheetCategory] {
        var seen = Set<String>()
        return places.compactMap { place in
            guard seen.insert(place.category).inserted else { return nil }
            return MorphingBottomSheetCategory(name: place.category, systemImage: place.systemImage, tint: place.tint)
        }
    }

    /// Compact: quick category filters under the search bar.
    private var compactLayout: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(categories, id: \.self) { item in
                    MorphingBottomSheetChip(category: item, isSelected: category == item.name) {
                        withAnimation(.snappy) { category = category == item.name ? nil : item.name }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .padding(.top, 12)
    }

    /// Medium: a grouped list of nearby places.
    private var mediumLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Nearby").font(.title3.bold())
                if let category {
                    Button {
                        withAnimation(.snappy) { self.category = nil }
                    } label: {
                        Label(category, systemImage: "xmark")
                            .font(.caption.weight(.semibold))
                            .labelStyle(MorphingBottomSheetTrailingIconLabel())
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color(.tertiarySystemFill), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(category) filter")
                }
                Spacer()
                Text(visiblePlaces.count == 1 ? "1 place" : "\(visiblePlaces.count) places")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)

            if visiblePlaces.isEmpty {
                emptyResults
            } else {
                VStack(spacing: 0) {
                    ForEach(visiblePlaces) { place in
                        MorphingBottomSheetRow(place: place, isSelected: selection == place.id) {
                            selection = place.id
                        }
                        if place.id != visiblePlaces.last?.id {
                            Divider().padding(.leading, 66)
                        }
                    }
                }
                .background(Color(.quaternarySystemFill), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, 16)
            }
        }
    }

    /// Large: rich cards with artwork, details and actions.
    private var largeLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.title2.bold())
                    Text("\(visiblePlaces.count) places · sorted by walking time")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)

                if visiblePlaces.isEmpty { emptyResults }

                ForEach(visiblePlaces) { place in
                    MorphingBottomSheetCard(place: place, isSelected: selection == place.id) {
                        selection = place.id
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
    }

    private var emptyResults: some View {
        Text(query.isEmpty ? "No places in this category" : "No results for “\(query)”")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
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
                snap(to: target, velocity: -value.velocity.height, distance: heights[target]! - current)
            }
    }

    private func snap(to target: MorphingBottomSheetDetent, velocity: CGFloat, distance: CGFloat) {
        if target != .large { searchFocused = false }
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
        let bottom = geo.safeAreaInsets.bottom
        let total = geo.size.height + bottom
        let compact = compactHeight + bottom
        return [
            .compact: compact,
            .medium: max(total * 0.5, compact + 220),
            .large: total - 6,
        ]
    }

    /// Resting height minus the drag, with rubber-banding past the ends.
    private func liveHeight(_ heights: [MorphingBottomSheetDetent: CGFloat]) -> CGFloat {
        let raw = heights[resting]! - translation
        let low = heights[.compact]!, high = heights[.large]!
        if raw > high { return high + rubberBand(raw - high) }
        if raw < low { return low - rubberBand(low - raw) }
        return raw
    }

    private func rubberBand(_ overshoot: CGFloat) -> CGFloat {
        let limit: CGFloat = 60
        return limit * (1 - 1 / (overshoot / limit * 0.55 + 1))
    }

    private func nearest(to height: CGFloat, _ heights: [MorphingBottomSheetDetent: CGFloat]) -> MorphingBottomSheetDetent {
        MorphingBottomSheetDetent.allCases.min { abs(heights[$0]! - height) < abs(heights[$1]! - height) } ?? .compact
    }

    private func label(for detent: MorphingBottomSheetDetent) -> String {
        switch detent {
        case .compact: "Collapsed"
        case .medium: "Half height"
        case .large: "Expanded"
        }
    }
}

// MARK: - Pieces

/// Blur-and-fade morph between layouts; the incoming layout rises slightly.
struct MorphingBottomSheetMorph: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .blur(radius: phase.isIdentity ? 0 : 8)
            .scaleEffect(phase.isIdentity ? 1 : 0.97, anchor: .top)
            .offset(y: phase == .willAppear ? 18 : 0)
    }
}

/// Liquid Glass on iOS 26 that turns opaque as the sheet reaches large, material before.
struct MorphingBottomSheetSurface<S: Shape>: View {
    let shape: S
    let opacity: CGFloat

    var body: some View {
        ZStack {
            if #available(iOS 26.0, *) {
                Color.clear.glassEffect(.regular, in: shape)
            } else {
                shape.fill(.regularMaterial)
            }
            shape.fill(Color(.systemBackground).opacity(opacity))
        }
    }
}

struct MorphingBottomSheetGlass<S: Shape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: shape)
        } else {
            content
                .background(.regularMaterial, in: shape)
                .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
        }
    }
}

struct MorphingBottomSheetMapButton: View {
    let systemImage: String
    let label: String
    var tint: Color = .primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct MorphingBottomSheetUserDot: View {
    var body: some View {
        Circle()
            .fill(.blue)
            .frame(width: 16, height: 16)
            .overlay { Circle().stroke(.white, lineWidth: 3) }
            .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
            .background { Circle().fill(.blue.opacity(0.16)).frame(width: 64, height: 64) }
            .accessibilityLabel("My location")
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
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(.white)
            }
    }
}

struct MorphingBottomSheetChip: View {
    let category: MorphingBottomSheetCategory
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: category.systemImage)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(category.tint.gradient, in: Circle())
                Text(category.name)
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.leading, 5)
            .padding(.trailing, 13)
            .frame(height: 34)
            .background(isSelected ? category.tint.opacity(0.18) : Color(.tertiarySystemFill), in: Capsule())
            .overlay { Capsule().strokeBorder(isSelected ? category.tint : .clear, lineWidth: 1.5) }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(category.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct MorphingBottomSheetTrailingIconLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title
            configuration.icon.imageScale(.small)
        }
    }
}

struct MorphingBottomSheetRating: View {
    let place: MorphingBottomSheetPlace

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill").foregroundStyle(.orange)
            Text(place.rating, format: .number.precision(.fractionLength(1)))
        }
    }
}

struct MorphingBottomSheetRow: View {
    let place: MorphingBottomSheetPlace
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                MorphingBottomSheetBadge(place: place, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name)
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                    Text("\(place.subtitle) · \(place.walkMinutes) min walk")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                MorphingBottomSheetRating(place: place)
                    .font(.subheadline.weight(.medium))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(isSelected ? place.tint.opacity(0.14) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

struct MorphingBottomSheetCard: View {
    let place: MorphingBottomSheetPlace
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name).font(.headline)
                    Text("\(place.subtitle) · \(place.neighborhood)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                stats
                Label(place.address, systemImage: "mappin")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                actions
            }
            .padding(14)
        }
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(isSelected ? place.tint : .clear, lineWidth: 2)
        }
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture(perform: onSelect)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Mesh-gradient artwork in the place's tint, with its symbol.
    private var hero: some View {
        ZStack(alignment: .topLeading) {
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [0.62, 0.42], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ],
                colors: [
                    place.tint.mix(with: .white, by: 0.25), place.tint, place.tint.mix(with: .black, by: 0.2),
                    place.tint, place.tint.mix(with: .white, by: 0.1), place.tint.mix(with: .black, by: 0.3),
                    place.tint.mix(with: .black, by: 0.15), place.tint.mix(with: .black, by: 0.3), place.tint.mix(with: .black, by: 0.45),
                ]
            )
            Image(systemName: place.systemImage)
                .font(.system(size: 120, weight: .semibold))
                .foregroundStyle(.white.opacity(0.12))
                .offset(x: 190, y: 10)
            Image(systemName: place.systemImage)
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(18)
            Text(place.isOpen ? "Open" : "Closed")
                .font(.caption.weight(.bold))
                .foregroundStyle(place.isOpen ? .green : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.thinMaterial, in: Capsule())
                .padding(12)
        }
        .frame(height: 128)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous))
        .accessibilityHidden(true)
    }

    private var stats: some View {
        HStack(spacing: 14) {
            HStack(spacing: 4) {
                MorphingBottomSheetRating(place: place)
                Text("(\(place.reviewCount, format: .number.notation(.compactName)))")
                    .foregroundStyle(.secondary)
            }
            Label("\(place.walkMinutes) min", systemImage: "figure.walk")
            Label(place.hours, systemImage: "clock")
                .foregroundStyle(place.isOpen ? .primary : .secondary)
        }
        .font(.subheadline.weight(.medium))
        .labelStyle(MorphingBottomSheetCompactLabel())
        .lineLimit(1)
        .minimumScaleFactor(0.85)
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button(action: onSelect) {
                Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(place.tint)

            ShareLink(item: "\(place.name), \(place.address), Lisbon") {
                Label("Share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(Color.primary)
        }
        .font(.subheadline.weight(.semibold))
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    }
}

struct MorphingBottomSheetCompactLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.foregroundStyle(.secondary)
            configuration.title
        }
    }
}

// MARK: - Preview

#Preview("Morphing Bottom Sheet") {
    @Previewable @State var detent: MorphingBottomSheetDetent = .compact
    @Previewable @State var selection: MorphingBottomSheetPlace.ID?
    MorphingBottomSheet(detent: $detent, selection: $selection) { place in
        print("Selected \(place.name)")
    }
}
