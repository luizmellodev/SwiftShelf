import SwiftUI

// MARK: - Model

/// One photo in a `PinchPhotoGrid`. The "image" is a gradient plus an SF
/// Symbol, so the snippet needs no assets.
public struct PinchPhotoGridPhoto: Identifiable, Hashable {
    public let id: Int
    public let title: String
    public let date: String
    public let systemImage: String
    /// Two colors for the diagonal gradient.
    public let colors: [Color]

    public init(id: Int, title: String, date: String, systemImage: String, colors: [Color]) {
        self.id = id
        self.title = title
        self.date = date
        self.systemImage = systemImage
        self.colors = colors.isEmpty ? [.gray, .gray] : colors
    }

    public static let samples: [PinchPhotoGridPhoto] = {
        let places = ["Lisbon", "Porto", "Sintra", "Madeira", "Algarve", "Cascais", "Évora", "Nazaré"]
        let months = ["Jun", "Jul", "Aug", "Sep"]
        let symbols = ["mountain.2.fill", "sun.max.fill", "leaf.fill", "water.waves", "cloud.sun.fill", "building.columns.fill",
                       "tram.fill", "fork.knife", "camera.macro", "sailboat.fill", "moon.stars.fill", "tree.fill"]
        let palettes: [[Color]] = [
            [Color(red: 0.98, green: 0.62, blue: 0.36), Color(red: 0.86, green: 0.26, blue: 0.36)],
            [Color(red: 0.36, green: 0.72, blue: 0.94), Color(red: 0.16, green: 0.36, blue: 0.78)],
            [Color(red: 0.52, green: 0.80, blue: 0.52), Color(red: 0.12, green: 0.50, blue: 0.42)],
            [Color(red: 0.98, green: 0.84, blue: 0.42), Color(red: 0.94, green: 0.50, blue: 0.22)],
            [Color(red: 0.62, green: 0.56, blue: 0.92), Color(red: 0.30, green: 0.24, blue: 0.62)],
            [Color(red: 0.94, green: 0.56, blue: 0.66), Color(red: 0.62, green: 0.22, blue: 0.46)],
            [Color(red: 0.40, green: 0.84, blue: 0.82), Color(red: 0.10, green: 0.46, blue: 0.62)],
            [Color(red: 0.78, green: 0.70, blue: 0.60), Color(red: 0.42, green: 0.34, blue: 0.28)],
        ]
        return (0..<60).map { i in
            PinchPhotoGridPhoto(
                id: i,
                title: places[(i / 5) % places.count],
                date: "\(months[(i / 15) % months.count]) \(1 + (i * 7) % 28)",
                systemImage: symbols[(i * 5) % symbols.count],
                colors: palettes[(i * 3 + i / 4) % palettes.count]
            )
        }
    }()
}

// MARK: - Layout

/// A square-tile grid that accepts a *fractional* column count. Between two
/// whole counts each tile's frame is interpolated, so a pinch (or an
/// animated change, via `animatableData`) morphs every tile continuously.
struct PinchPhotoGridLayout: Layout {
    var columns: CGFloat
    var spacing: CGFloat

    var animatableData: CGFloat {
        get { columns }
        set { columns = newValue }
    }

    static func tileFrame(_ index: Int, columns: CGFloat, width: CGFloat, spacing: CGFloat) -> CGRect {
        let c = min(max(columns, 1), 6)
        let lower = floor(c)
        let t = c - lower
        let a = wholeFrame(index, columns: Int(lower), width: width, spacing: spacing)
        guard t > 0.0001 else { return a }
        let b = wholeFrame(index, columns: Int(lower) + 1, width: width, spacing: spacing)
        return CGRect(
            x: a.minX + (b.minX - a.minX) * t,
            y: a.minY + (b.minY - a.minY) * t,
            width: a.width + (b.width - a.width) * t,
            height: a.height + (b.height - a.height) * t
        )
    }

    static func contentHeight(count: Int, columns: CGFloat, width: CGFloat, spacing: CGFloat) -> CGFloat {
        guard count > 0 else { return 0 }
        func whole(_ n: Int) -> CGFloat {
            let side = (width - spacing * CGFloat(n - 1)) / CGFloat(n)
            let rows = CGFloat((count + n - 1) / n)
            return rows * side + max(rows - 1, 0) * spacing
        }
        let c = min(max(columns, 1), 6)
        let lower = floor(c)
        let t = c - lower
        guard t > 0.0001 else { return whole(Int(lower)) }
        return whole(Int(lower)) + (whole(Int(lower) + 1) - whole(Int(lower))) * t
    }

    private static func wholeFrame(_ index: Int, columns n: Int, width: CGFloat, spacing: CGFloat) -> CGRect {
        let side = (width - spacing * CGFloat(n - 1)) / CGFloat(n)
        let row = index / n
        let column = index % n
        return CGRect(x: CGFloat(column) * (side + spacing), y: CGFloat(row) * (side + spacing), width: side, height: side)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 390
        return CGSize(width: width, height: Self.contentHeight(count: subviews.count, columns: columns, width: width, spacing: spacing))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, subview) in subviews.enumerated() {
            let frame = Self.tileFrame(index, columns: columns, width: bounds.width, spacing: spacing)
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }
}

// MARK: - Pinch Photo Grid

/// A photo library grid you pinch to resize. Pinching changes the column
/// count (1–6) continuously, every tile morphing to its new frame while the
/// photo under your fingers stays put; on release it springs to the nearest
/// whole count. Tap a tile to open it with a zoom transition.
///
/// Must live inside a `NavigationStack` (the detail is pushed).
public struct PinchPhotoGrid: View {
    let photos: [PinchPhotoGridPhoto]
    var spacing: CGFloat
    var externalColumns: Binding<Int>?

    /// The tile under the pinch, held in place while the layout changes.
    private struct Anchor {
        let index: Int
        let unitY: CGFloat
        let viewportY: CGFloat
    }

    @State private var localColumns: Int
    @State private var live: CGFloat
    @State private var pinchStart: CGFloat?
    @State private var anchor: Anchor?
    @State private var scroll = ScrollPosition(idType: Int.self)
    @State private var offsetY: CGFloat = 0
    @State private var viewport: CGSize = .zero
    @State private var opened: PinchPhotoGridPhoto?
    @State private var openCount = 0
    @Namespace private var zoom

    private let snap = Animation.spring(response: 0.42, dampingFraction: 0.84)

    /// - Parameter columns: Bind it to drive the column count from outside (for example −/+ buttons).
    public init(photos: [PinchPhotoGridPhoto] = PinchPhotoGridPhoto.samples, columns: Binding<Int>? = nil, initialColumns: Int = 3, spacing: CGFloat = 2) {
        self.photos = photos
        self.spacing = spacing
        self.externalColumns = columns
        let start = min(max(columns?.wrappedValue ?? initialColumns, 1), 6)
        _localColumns = State(initialValue: start)
        _live = State(initialValue: CGFloat(start))
    }

    private var columns: Int { externalColumns?.wrappedValue ?? localColumns }

    public var body: some View {
        ScrollView {
            PinchPhotoGridLayout(columns: live, spacing: spacing) {
                ForEach(photos) { photo in
                    Button {
                        opened = photo
                        openCount += 1
                    } label: {
                        PinchPhotoGridTile(photo: photo)
                    }
                    .buttonStyle(PinchPhotoGridPressStyle())
                    .matchedTransitionSource(id: photo.id, in: zoom)
                    .accessibilityLabel("\(photo.title), \(photo.date)")
                    .accessibilityHint("Opens the photo")
                }
            }
        }
        .scrollPosition($scroll)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, new in
            offsetY = new
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { viewport = $0 }
        .simultaneousGesture(magnify)
        .navigationDestination(item: $opened) { photo in
            PinchPhotoGridDetail(photo: photo)
                .navigationTransition(.zoom(sourceID: photo.id, in: zoom))
        }
        .onChange(of: columns) { _, new in
            guard pinchStart == nil, CGFloat(new) != live else { return }
            anchor = makeAnchor(at: CGPoint(x: viewport.width / 2, y: viewport.height / 2))
            withAnimation(snap) {
                live = CGFloat(new)
                keepAnchor(columns: live)
            }
            anchor = nil
        }
        .sensoryFeedback(.selection, trigger: Int(live.rounded()))
        .sensoryFeedback(.impact(weight: .light), trigger: openCount)
    }

    // MARK: Pinch

    private var magnify: some Gesture {
        MagnifyGesture(minimumScaleDelta: 0.01)
            .onChanged { value in
                if pinchStart == nil {
                    pinchStart = live
                    anchor = makeAnchor(at: value.startLocation)
                }
                // Spreading the fingers (magnification > 1) means fewer, bigger tiles.
                let raw = (pinchStart ?? live) / max(value.magnification, 0.05)
                live = min(max(raw, 1), 6)
                keepAnchor(columns: live)
            }
            .onEnded { _ in
                let target = Int(live.rounded())
                withAnimation(snap) {
                    live = CGFloat(target)
                    keepAnchor(columns: live)
                }
                pinchStart = nil
                anchor = nil
                setColumns(target)
            }
    }

    private func setColumns(_ value: Int) {
        let clamped = min(max(value, 1), 6)
        if let externalColumns {
            externalColumns.wrappedValue = clamped
        } else {
            localColumns = clamped
        }
    }

    /// Finds the tile under a viewport point and where on it the point falls.
    private func makeAnchor(at point: CGPoint) -> Anchor? {
        guard viewport.width > 0, !photos.isEmpty else { return nil }
        let content = CGPoint(x: point.x, y: point.y + offsetY)
        var best = 0
        var bestDistance = CGFloat.infinity
        for index in photos.indices {
            let frame = PinchPhotoGridLayout.tileFrame(index, columns: live, width: viewport.width, spacing: spacing)
            if frame.contains(content) { best = index; bestDistance = 0; break }
            let distance = hypot(frame.midX - content.x, frame.midY - content.y)
            if distance < bestDistance { best = index; bestDistance = distance }
        }
        let frame = PinchPhotoGridLayout.tileFrame(best, columns: live, width: viewport.width, spacing: spacing)
        let unitY = frame.height > 0 ? (content.y - frame.minY) / frame.height : 0.5
        return Anchor(index: best, unitY: min(max(unitY, 0), 1), viewportY: point.y)
    }

    /// Scrolls so the anchored tile stays under the same viewport point.
    private func keepAnchor(columns: CGFloat) {
        guard let anchor, viewport.width > 0 else { return }
        let frame = PinchPhotoGridLayout.tileFrame(anchor.index, columns: columns, width: viewport.width, spacing: spacing)
        let contentHeight = PinchPhotoGridLayout.contentHeight(count: photos.count, columns: columns, width: viewport.width, spacing: spacing)
        let target = frame.minY + anchor.unitY * frame.height - anchor.viewportY
        let maxOffset = max(contentHeight - viewport.height, 0)
        scroll.scrollTo(y: min(max(target, 0), maxOffset))
    }
}

// MARK: - Tile

private struct PinchPhotoGridTile: View {
    let photo: PinchPhotoGridPhoto

    var body: some View {
        GeometryReader { proxy in
            let side = proxy.size.width
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: photo.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: photo.systemImage)
                    .font(.system(size: max(side * 0.3, 8), weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .shadow(color: .black.opacity(0.15), radius: side * 0.03, y: side * 0.02)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Captions only once tiles are big enough to read them.
                VStack(alignment: .leading, spacing: 2) {
                    Text(photo.title).font(.headline)
                    Text(photo.date).font(.caption).opacity(0.8)
                }
                .foregroundStyle(.white)
                .padding(14)
                .opacity(side > 220 ? 1 : 0)
                .animation(.easeOut(duration: 0.2), value: side > 220)
            }
            .clipShape(RoundedRectangle(cornerRadius: min(side * 0.035, 10), style: .continuous))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

private struct PinchPhotoGridPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Detail

private struct PinchPhotoGridDetail: View {
    let photo: PinchPhotoGridPhoto

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ZStack {
                LinearGradient(colors: photo.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: photo.systemImage)
                    .font(.system(size: 96, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
            }
            .aspectRatio(3 / 4, contentMode: .fit)
            .accessibilityLabel("\(photo.title) photo")
            Spacer(minLength: 0)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(photo.title).font(.headline)
                    Text(photo.date).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "heart").font(.title3)
                Image(systemName: "square.and.arrow.up").font(.title3).padding(.leading, 18)
            }
            .padding(20)
        }
        .background(Color(.systemBackground))
        .navigationTitle(photo.date)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Preview

#Preview("Pinch Photo Grid") {
    NavigationStack {
        PinchPhotoGrid()
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.inline)
    }
}
