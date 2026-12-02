import SwiftUI

// MARK: - Model

/// One pin in a `MasonryZoomGrid`. Artwork is a mesh gradient plus an SF Symbol,
/// so the snippet needs no image assets — swap `MasonryZoomGridArtwork` for your own image view.
public struct MasonryZoomGridItem: Identifiable, Hashable {
    public let id: String
    let title: String
    let creator: String
    let systemImage: String
    /// 3 colors, spread over a 3×3 mesh gradient.
    let colors: [Color]
    /// Height ÷ width of the artwork. Varied ratios are what make the masonry.
    let aspect: CGFloat
    let saves: Int
    let summary: String
    let tags: [String]

    public init(
        title: String,
        creator: String,
        systemImage: String,
        colors: [Color],
        aspect: CGFloat,
        saves: Int,
        summary: String,
        tags: [String] = []
    ) {
        precondition(colors.count == 3, "MasonryZoomGridItem needs 3 colors.")
        self.id = creator + title
        self.title = title
        self.creator = creator
        self.systemImage = systemImage
        self.colors = colors
        self.aspect = aspect
        self.saves = saves
        self.summary = summary
        self.tags = tags
    }

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// MARK: - Grid

/// A Pinterest-style two-column masonry grid. Tapping a card pushes its detail
/// with the native iOS 18 zoom transition: the artwork grows out of the card,
/// and Back (or the interactive swipe / pinch) shrinks it home into the same card.
///
/// Place it inside your existing `NavigationStack`; it pushes with
/// `navigationDestination(item:)` and never creates a stack of its own.
public struct MasonryZoomGrid: View {
    let items: [MasonryZoomGridItem]
    var spacing: CGFloat
    var accent: Color
    var onSave: (MasonryZoomGridItem, Bool) -> Void

    @Namespace private var zoom
    @State private var selected: MasonryZoomGridItem?
    @State private var saved: Set<String> = []

    public init(
        items: [MasonryZoomGridItem],
        spacing: CGFloat = 10,
        accent: Color = Color(red: 0.9, green: 0.05, blue: 0.17),
        onSave: @escaping (MasonryZoomGridItem, Bool) -> Void = { _, _ in }
    ) {
        self.items = items
        self.spacing = spacing
        self.accent = accent
        self.onSave = onSave
    }

    public var body: some View {
        ScrollView {
            MasonryZoomGridColumns(items: items, spacing: spacing) { item in
                MasonryZoomGridCard(
                    item: item,
                    isSaved: saved.contains(item.id),
                    accent: accent,
                    namespace: zoom,
                    sourceID: item.id
                ) { selected = item }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .navigationDestination(item: $selected) { item in
            MasonryZoomGridDetail(
                item: item,
                all: items,
                saved: $saved,
                accent: accent,
                namespace: zoom,
                depth: 0,
                onSave: onSave
            )
            .navigationTransition(.zoom(sourceID: item.id, in: zoom))
        }
        .sensoryFeedback(trigger: selected) { _, new in new == nil ? nil : .impact(weight: .light) }
    }
}

// MARK: - Layout

/// Deals items into two columns, always onto the shorter one, so the columns
/// stay balanced no matter the mix of aspect ratios.
private struct MasonryZoomGridColumns<Cell: View>: View {
    let items: [MasonryZoomGridItem]
    let spacing: CGFloat
    @ViewBuilder let cell: (MasonryZoomGridItem) -> Cell

    private var columns: [[MasonryZoomGridItem]] {
        var result: [[MasonryZoomGridItem]] = [[], []]
        var heights: [CGFloat] = [0, 0]
        for item in items {
            let target = heights[0] <= heights[1] ? 0 : 1
            result[target].append(item)
            heights[target] += item.aspect + 0.35 // + caption block
        }
        return result
    }

    var body: some View {
        HStack(alignment: .top, spacing: spacing) {
            ForEach(Array(columns.enumerated()), id: \.offset) { _, column in
                VStack(spacing: spacing + 8) {
                    ForEach(column) { item in cell(item) }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - Card

private struct MasonryZoomGridCard: View {
    let item: MasonryZoomGridItem
    let isSaved: Bool
    let accent: Color
    let namespace: Namespace.ID
    let sourceID: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                MasonryZoomGridArtwork(item: item, symbolSize: 38)
                    .aspectRatio(1 / item.aspect, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    // The zoom transition grows the detail out of exactly this shape.
                    .matchedTransitionSource(id: sourceID, in: namespace) { source in
                        source.clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .overlay(alignment: .topTrailing) {
                        if isSaved {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 26, height: 26)
                                .background(accent, in: Circle())
                                .padding(8)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }

                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .padding(.horizontal, 2)

                HStack(spacing: 6) {
                    MasonryZoomGridAvatar(name: item.creator, colors: item.colors, size: 18)
                    Text(item.creator)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 2)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: isSaved)
        }
        .buttonStyle(MasonryZoomGridPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title), by \(item.creator)\(isSaved ? ", saved" : "")")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Detail

/// The pushed pin: hero artwork, creator row, a Save button that morphs into
/// "Saved", and a "More like this" masonry whose cards zoom open again.
private struct MasonryZoomGridDetail: View {
    let item: MasonryZoomGridItem
    let all: [MasonryZoomGridItem]
    @Binding var saved: Set<String>
    let accent: Color
    let namespace: Namespace.ID
    /// How deep in related-pin pushes we are; keeps zoom source ids unique per level.
    let depth: Int
    let onSave: (MasonryZoomGridItem, Bool) -> Void

    @State private var related: MasonryZoomGridItem?
    @State private var appeared = false
    @State private var following = false

    private var isSaved: Bool { saved.contains(item.id) }
    private var relatedItems: [MasonryZoomGridItem] {
        let others = all.filter { $0.id != item.id }
        let offset = (all.firstIndex(of: item) ?? 0) % max(others.count, 1)
        return Array((others[offset...] + others[..<offset]).prefix(4))
    }

    private func relatedSourceID(_ other: MasonryZoomGridItem) -> String { "related-\(depth)-\(other.id)" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                MasonryZoomGridArtwork(item: item, symbolSize: 110)
                    .aspectRatio(1 / min(max(item.aspect, 0.85), 1.3), contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                    .accessibilityLabel(item.title)

                Group {
                    creatorRow
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.title)
                            .font(.title2.weight(.bold))
                        Text(item.summary)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    tagRow
                    relatedSection
                }
                .padding(.horizontal, 4)
                // Copy rises in just behind the zoom, so the hero lands first.
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 18)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 24)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: item.title) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Share")
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85).delay(0.18)) { appeared = true }
        }
        .navigationDestination(item: $related) { other in
            MasonryZoomGridDetail(
                item: other,
                all: all,
                saved: $saved,
                accent: accent,
                namespace: namespace,
                depth: depth + 1,
                onSave: onSave
            )
            .navigationTransition(.zoom(sourceID: relatedSourceID(other), in: namespace))
        }
    }

    // MARK: Sections

    private var creatorRow: some View {
        HStack(spacing: 10) {
            MasonryZoomGridAvatar(name: item.creator, colors: item.colors, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.creator)
                    .font(.subheadline.weight(.semibold))
                Text("\((item.saves + (isSaved ? 1 : 0)).formatted()) saves")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(item.saves + (isSaved ? 1 : 0))))
            }
            Spacer(minLength: 8)
            Button {
                withAnimation(.snappy) { following.toggle() }
            } label: {
                Text(following ? "Following" : "Follow")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(Color(.tertiarySystemFill), in: Capsule())
            }
            .buttonStyle(MasonryZoomGridPressStyle())
            .sensoryFeedback(.selection, trigger: following)
            saveButton
        }
    }

    /// Red "Save" pill morphs into a neutral "Saved" pill: the pin flips to a
    /// check, the width springs to fit the new label and the pill pops once.
    private var saveButton: some View {
        Button {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.62)) {
                if isSaved { saved.remove(item.id) } else { saved.insert(item.id) }
            }
            onSave(item, saved.contains(item.id))
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isSaved ? "checkmark" : "pin.fill")
                    .font(.system(size: 13, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                Text(isSaved ? "Saved" : "Save")
                    .font(.subheadline.weight(.semibold))
                    .contentTransition(.interpolate)
            }
            .foregroundStyle(isSaved ? Color(.systemBackground) : .white)
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background(Capsule().fill(isSaved ? Color.primary : accent))
            .keyframeAnimator(initialValue: CGFloat(1), trigger: isSaved) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                KeyframeTrack {
                    SpringKeyframe(1.12, duration: 0.14, spring: .snappy)
                    SpringKeyframe(1.0, duration: 0.4, spring: .bouncy)
                }
            }
        }
        .buttonStyle(MasonryZoomGridPressStyle())
        .sensoryFeedback(trigger: isSaved) { _, new in new ? .success : .impact(weight: .light) }
        .accessibilityLabel(isSaved ? "Saved" : "Save")
    }

    private var tagRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(item.tags, id: \.self) { tag in
                    Text(tag)
                        .font(.footnote.weight(.medium))
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(Color(.secondarySystemFill), in: Capsule())
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private var relatedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("More like this")
                .font(.headline)
                .padding(.top, 6)
            MasonryZoomGridColumns(items: relatedItems, spacing: 10) { other in
                MasonryZoomGridCard(
                    item: other,
                    isSaved: saved.contains(other.id),
                    accent: accent,
                    namespace: namespace,
                    sourceID: relatedSourceID(other)
                ) { related = other }
            }
        }
    }
}

// MARK: - Pieces

private struct MasonryZoomGridArtwork: View {
    let item: MasonryZoomGridItem
    let symbolSize: CGFloat

    var body: some View {
        let c = item.colors
        MeshGradient(
            width: 3, height: 3,
            points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.42, 0.58], [1, 0.5], [0, 1], [0.5, 1], [1, 1]],
            colors: [c[0], c[1], c[2], c[1], c[2], c[0], c[2], c[0], c[1]]
        )
        .overlay {
            Image(systemName: item.systemImage)
                .font(.system(size: symbolSize, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.white.opacity(0.92))
                .shadow(color: .black.opacity(0.18), radius: symbolSize * 0.3, y: symbolSize * 0.1)
        }
    }
}

private struct MasonryZoomGridAvatar: View {
    let name: String
    let colors: [Color]
    let size: CGFloat

    private var initials: String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }

    var body: some View {
        Circle()
            .fill(LinearGradient(colors: [colors[0], colors[2]], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                Text(initials)
                    .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

private struct MasonryZoomGridPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Sample Data

public extension MasonryZoomGridItem {
    static let samples: [MasonryZoomGridItem] = {
        func hsb(_ h: Double, _ s: Double, _ b: Double) -> Color { Color(hue: h, saturation: s, brightness: b) }
        return [
            .init(title: "Linen kitchen, morning light", creator: "Hannah Okafor", systemImage: "cup.and.saucer.fill",
                  colors: [hsb(0.08, 0.35, 0.92), hsb(0.05, 0.55, 0.78), hsb(0.11, 0.25, 0.97)], aspect: 1.35, saves: 4_812,
                  summary: "Lime-washed walls, open oak shelving and a single brass sconce. Everything you need, nothing you don't.",
                  tags: ["Kitchen", "Warm minimal", "Oak"]),
            .init(title: "Desert road at golden hour", creator: "Mateo Ruiz", systemImage: "sun.haze.fill",
                  colors: [hsb(0.06, 0.7, 0.98), hsb(0.97, 0.45, 0.85), hsb(0.1, 0.6, 0.95)], aspect: 1.0, saves: 12_407,
                  summary: "Route 62 just before sunset. Pull over at mile 18, the light hits the ridge for about six minutes.",
                  tags: ["Road trip", "Golden hour", "Arizona"]),
            .init(title: "Tiny balcony herb garden", creator: "Priya Nair", systemImage: "leaf.fill",
                  colors: [hsb(0.3, 0.35, 0.72), hsb(0.36, 0.5, 0.55), hsb(0.22, 0.3, 0.85)], aspect: 1.55, saves: 3_096,
                  summary: "Basil, thyme and Thai chili in railing planters. Drip irrigation from a single 5 L bottle keeps it alive all summer.",
                  tags: ["Balcony", "Herbs", "Small space"]),
            .init(title: "Fjord kayak weekend", creator: "Jonas Berg", systemImage: "water.waves",
                  colors: [hsb(0.56, 0.7, 0.55), hsb(0.5, 0.55, 0.7), hsb(0.6, 0.45, 0.85)], aspect: 1.2, saves: 8_955,
                  summary: "Two nights paddling Nærøyfjord. Wild camping is allowed above the tide line. Bring a dry bag for everything.",
                  tags: ["Norway", "Kayak", "Camping"]),
            .init(title: "Ceramics studio glaze tests", creator: "Aiko Tanaka", systemImage: "paintpalette.fill",
                  colors: [hsb(0.04, 0.4, 0.8), hsb(0.52, 0.3, 0.7), hsb(0.09, 0.2, 0.92)], aspect: 1.25, saves: 2_341,
                  summary: "Twelve test tiles of celadon over iron red. The thick-dip ones broke into the best pooling.",
                  tags: ["Ceramics", "Glaze", "Studio"]),
            .init(title: "Brutalist stairwell study", creator: "Elena Varga", systemImage: "building.columns.fill",
                  colors: [hsb(0.6, 0.06, 0.62), hsb(0.58, 0.1, 0.45), hsb(0.08, 0.08, 0.8)], aspect: 1.6, saves: 6_120,
                  summary: "Board-formed concrete and one skylight. Shot at noon so the shadows fall straight down the spiral.",
                  tags: ["Architecture", "Concrete", "Light"]),
            .init(title: "Night market noodles", creator: "Kenji Mori", systemImage: "flame.fill",
                  colors: [hsb(0.01, 0.75, 0.78), hsb(0.07, 0.8, 0.95), hsb(0.95, 0.6, 0.5)], aspect: 0.95, saves: 15_782,
                  summary: "Hand-pulled noodles, chili oil, a whole bunch of scallions. Stall 41, open until two.",
                  tags: ["Street food", "Taipei", "Noodles"]),
            .init(title: "Alpine hut reading nook", creator: "Clara Weiss", systemImage: "books.vertical.fill",
                  colors: [hsb(0.07, 0.45, 0.6), hsb(0.09, 0.3, 0.82), hsb(0.04, 0.5, 0.45)], aspect: 1.3, saves: 9_430,
                  summary: "A window seat, a wool blanket and a stack of paperbacks. Snowed in for two days, no complaints.",
                  tags: ["Cozy", "Cabin", "Reading"]),
            .init(title: "Vinyl corner setup", creator: "Marcus Bell", systemImage: "hifispeaker.fill",
                  colors: [hsb(0.62, 0.35, 0.35), hsb(0.08, 0.5, 0.7), hsb(0.6, 0.2, 0.6)], aspect: 1.1, saves: 5_204,
                  summary: "Walnut credenza, a restored '78 turntable and bookshelf speakers on cork pads.",
                  tags: ["Hi-fi", "Vinyl", "Living room"]),
            .init(title: "Coastal cycling route", creator: "Inês Costa", systemImage: "bicycle",
                  colors: [hsb(0.52, 0.45, 0.88), hsb(0.14, 0.3, 0.95), hsb(0.55, 0.6, 0.7)], aspect: 1.45, saves: 7_668,
                  summary: "Cascais to Guincho along the ciclovia. 18 km of ocean on your right and a headwind on the way back.",
                  tags: ["Cycling", "Lisbon", "Coast"]),
        ]
    }()
}

// MARK: - Preview

#Preview("Masonry Zoom Grid") {
    NavigationStack {
        MasonryZoomGrid(items: MasonryZoomGridItem.samples)
            .navigationTitle("Discover")
    }
}
