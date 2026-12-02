import SwiftUI

// MARK: - Model

/// A suggestion row shown under the search field. Artwork is an SF Symbol on a
/// tinted tile, so the snippet needs no image assets.
public struct ExpandingSearchBarItem: Identifiable, Hashable {
    public let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color

    public init(title: String, subtitle: String, systemImage: String, tint: Color) {
        self.id = title + subtitle
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.tint = tint
    }

    public static let samples: [ExpandingSearchBarItem] = [
        .init(title: "Dune", subtitle: "Frank Herbert · Sci-fi", systemImage: "sun.dust.fill", tint: .orange),
        .init(title: "Dune Messiah", subtitle: "Frank Herbert · Sci-fi", systemImage: "moon.stars.fill", tint: .indigo),
        .init(title: "Project Hail Mary", subtitle: "Andy Weir · Sci-fi", systemImage: "sparkles", tint: .teal),
        .init(title: "The Overstory", subtitle: "Richard Powers · Fiction", systemImage: "tree.fill", tint: .green),
        .init(title: "Piranesi", subtitle: "Susanna Clarke · Fantasy", systemImage: "building.columns.fill", tint: .blue),
        .init(title: "Educated", subtitle: "Tara Westover · Memoir", systemImage: "mountain.2.fill", tint: .brown),
        .init(title: "Klara and the Sun", subtitle: "Kazuo Ishiguro · Fiction", systemImage: "sun.max.fill", tint: .yellow),
    ]

    public static let recentSamples: [String] = ["Ursula K. Le Guin", "Short story collections", "Hugo winners 2024"]
}

// MARK: - Search Bar

/// A top bar with a large title and a round search button. Tapping the button
/// morphs the circle into a full-width capsule field (one matched-geometry
/// background, so the shape stretches rather than cross-fades) while the title
/// slides away and the keyboard focuses. Recent searches and suggestions drop
/// in below with a stagger; Cancel morphs everything back.
///
/// Bind `isSearching` / `text` to drive it from outside (deep links, demos).
public struct ExpandingSearchBar<Content: View>: View {
    let title: String
    @Binding var text: String
    @Binding var isSearching: Bool
    var recents: [String]
    var suggestions: [ExpandingSearchBarItem]
    var onSubmit: (String) -> Void
    var onSelect: (ExpandingSearchBarItem) -> Void
    let content: Content

    @Namespace private var morph
    @FocusState private var focused: Bool
    /// Geometry state; follows `isSearching` with a spring.
    @State private var expanded = false
    /// Drives the staggered drop-in of the result rows.
    @State private var showRows = false
    @State private var recentList: [String]
    @State private var picked = 0

    private let barHeight: CGFloat = 44
    private let spring = Animation.spring(response: 0.42, dampingFraction: 0.82)

    public init(
        _ title: String,
        text: Binding<String>,
        isSearching: Binding<Bool>,
        recents: [String] = ExpandingSearchBarItem.recentSamples,
        suggestions: [ExpandingSearchBarItem] = ExpandingSearchBarItem.samples,
        onSubmit: @escaping (String) -> Void = { _ in },
        onSelect: @escaping (ExpandingSearchBarItem) -> Void = { _ in },
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self._text = text
        self._isSearching = isSearching
        self.recents = recents
        self.suggestions = suggestions
        self.onSubmit = onSubmit
        self.onSelect = onSelect
        self.content = content()
        self._recentList = State(initialValue: recents)
    }

    public var body: some View {
        VStack(spacing: 0) {
            bar
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 12)

            ZStack(alignment: .top) {
                content
                    .opacity(expanded ? 0 : 1)
                    .scaleEffect(expanded ? 0.96 : 1, anchor: .top)
                    .blur(radius: expanded ? 8 : 0)
                    .allowsHitTesting(!expanded)
                    .accessibilityHidden(expanded)

                if expanded {
                    results
                        .transition(.opacity)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .onChange(of: isSearching) { _, new in setExpanded(new) }
        .onAppear { if isSearching { setExpanded(true) } }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: expanded)
        .sensoryFeedback(.selection, trigger: picked)
    }

    // MARK: Bar

    private var bar: some View {
        HStack(spacing: 12) {
            if !expanded {
                Text(title)
                    .font(.system(size: 34, weight: .bold))
                    .lineLimit(1)
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .offset(x: -60).combined(with: .opacity)
                    ))
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 0)

                Button { isSearching = true } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.primary)
                        .matchedGeometryEffect(id: "icon", in: morph)
                        .frame(width: barHeight, height: barHeight)
                        .background { fieldBackground }
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Search")
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .matchedGeometryEffect(id: "icon", in: morph)

                    TextField("Books, authors, genres", text: $text)
                        .focused($focused)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                        .onSubmit(submit)
                        .transition(.opacity.combined(with: .offset(x: -12)))

                    if !text.isEmpty {
                        Button { text = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityLabel("Clear text")
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: barHeight)
                .background { fieldBackground }
                .animation(.snappy(duration: 0.2), value: text.isEmpty)

                Button("Cancel") { isSearching = false }
                    .font(.body.weight(.medium))
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .frame(height: barHeight)
    }

    /// The single shape that morphs: a 44pt-tall rounded rect is a circle at
    /// 44×44 and a capsule when stretched, so one matched id covers both.
    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: barHeight / 2, style: .continuous)
            .fill(Color(.tertiarySystemFill))
            .matchedGeometryEffect(id: "field", in: morph)
    }

    // MARK: Results

    private var query: String { text.trimmingCharacters(in: .whitespaces) }

    private var filtered: [ExpandingSearchBarItem] {
        guard !query.isEmpty else { return Array(suggestions.prefix(4)) }
        return suggestions.filter {
            $0.title.localizedCaseInsensitiveContains(query) || $0.subtitle.localizedCaseInsensitiveContains(query)
        }
    }

    private var results: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if query.isEmpty, !recentList.isEmpty {
                    sectionHeader("Recent", index: 0) {
                        Button("Clear") {
                            withAnimation(.snappy) { recentList.removeAll() }
                        }
                        .font(.subheadline)
                    }
                    ForEach(Array(recentList.enumerated()), id: \.element) { index, recent in
                        recentRow(recent)
                            .modifier(ExpandingSearchBarDropIn(visible: showRows, index: index + 1))
                    }
                }

                if !query.isEmpty {
                    Button(action: submit) {
                        HStack(spacing: 14) {
                            Image(systemName: "magnifyingglass")
                                .frame(width: 40, height: 40)
                                .foregroundStyle(.tint)
                            Text("Search for “\(query)”")
                                .foregroundStyle(.primary)
                            Spacer()
                        }
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                sectionHeader(query.isEmpty ? "Suggested" : "Top results", index: recentList.count + 1) { EmptyView() }
                    .padding(.top, 14)

                if filtered.isEmpty {
                    Text("No matches in your library")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                }

                ForEach(Array(filtered.enumerated()), id: \.element.id) { index, item in
                    suggestionRow(item)
                        .modifier(ExpandingSearchBarDropIn(visible: showRows, index: recentList.count + 2 + index))
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.horizontal, 20)
            .animation(.snappy(duration: 0.28), value: filtered)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func sectionHeader<Trailing: View>(_ label: String, index: Int, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack {
            Text(label).font(.headline)
            Spacer()
            trailing()
        }
        .padding(.bottom, 6)
        .modifier(ExpandingSearchBarDropIn(visible: showRows, index: index))
    }

    private func recentRow(_ recent: String) -> some View {
        Button {
            picked += 1
            text = recent
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 40)
                Text(recent).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "arrow.up.left")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Recent search, \(recent)")
    }

    private func suggestionRow(_ item: ExpandingSearchBarItem) -> some View {
        Button {
            picked += 1
            onSelect(item)
        } label: {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(item.tint.gradient)
                    .frame(width: 40, height: 52)
                    .overlay {
                        Image(systemName: item.systemImage)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text(highlighted(item.title)).foregroundStyle(.primary)
                    Text(item.subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.title), \(item.subtitle)")
    }

    /// Bolds the part of the title that matches the query.
    private func highlighted(_ string: String) -> AttributedString {
        var attributed = AttributedString(string)
        if !query.isEmpty, let range = attributed.range(of: query, options: .caseInsensitive) {
            attributed[range].font = .body.weight(.bold)
        }
        return attributed
    }

    // MARK: Logic

    private func setExpanded(_ value: Bool) {
        guard value != expanded else { return }
        if value {
            withAnimation(spring) { expanded = true }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.12))
                showRows = true
                focused = true
            }
        } else {
            focused = false
            showRows = false
            withAnimation(spring) {
                expanded = false
                text = ""
            }
        }
    }

    private func submit() {
        guard !query.isEmpty else { return }
        withAnimation(.snappy) {
            recentList.removeAll { $0.caseInsensitiveCompare(query) == .orderedSame }
            recentList.insert(query, at: 0)
            recentList = Array(recentList.prefix(5))
        }
        onSubmit(query)
    }
}

/// Rows fall in from slightly above, one after another.
struct ExpandingSearchBarDropIn: ViewModifier {
    let visible: Bool
    let index: Int

    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : -14)
            .animation(
                visible
                    ? .spring(response: 0.45, dampingFraction: 0.8).delay(0.04 * Double(index))
                    : .easeOut(duration: 0.12),
                value: visible
            )
    }
}

// MARK: - Sample content

/// A small "library" page used by the preview and the showcase demo.
public struct ExpandingSearchBarSampleContent: View {
    public init() {}

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Continue reading")
                    .font(.headline)
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.orange.gradient)
                        .frame(width: 64, height: 88)
                        .overlay { Image(systemName: "sun.dust.fill").foregroundStyle(.white).font(.title3) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Dune").font(.headline)
                        Text("Frank Herbert").font(.subheadline).foregroundStyle(.secondary)
                        ProgressView(value: 0.62).tint(.orange)
                        Text("62% · 4h 10m left").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                Text("Your shelf")
                    .font(.headline)
                    .padding(.top, 6)
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(ExpandingSearchBarItem.samples) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(item.tint.gradient)
                                .aspectRatio(0.68, contentMode: .fit)
                                .overlay { Image(systemName: item.systemImage).foregroundStyle(.white).font(.title2) }
                            Text(item.title).font(.caption.weight(.semibold)).lineLimit(1)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }
}

// MARK: - Preview

#Preview("Expanding Search Bar") {
    @Previewable @State var text = ""
    @Previewable @State var searching = false
    ExpandingSearchBar("Library", text: $text, isSearching: $searching) {
        ExpandingSearchBarSampleContent()
    }
    .background(Color(.systemBackground))
}
