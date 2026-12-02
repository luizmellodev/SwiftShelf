import SwiftUI
import Charts

// MARK: - Model

/// A spending category: name, glyph and chart color.
public struct SpendingDashboardCategory: Identifiable, Hashable {
    public var id: String { name }
    public let name: String
    public let systemImage: String
    public let color: Color

    public init(name: String, systemImage: String, color: Color) {
        self.name = name
        self.systemImage = systemImage
        self.color = color
    }

    public static let samples: [SpendingDashboardCategory] = [
        .init(name: "Groceries", systemImage: "cart.fill", color: Color(red: 0.20, green: 0.70, blue: 0.45)),
        .init(name: "Dining", systemImage: "fork.knife", color: Color(red: 1.00, green: 0.55, blue: 0.20)),
        .init(name: "Transport", systemImage: "tram.fill", color: Color(red: 0.25, green: 0.55, blue: 0.98)),
        .init(name: "Shopping", systemImage: "bag.fill", color: Color(red: 0.93, green: 0.33, blue: 0.48)),
        .init(name: "Bills", systemImage: "bolt.fill", color: Color(red: 0.98, green: 0.78, blue: 0.20)),
    ]
}

/// One purchase total for a day and category.
public struct SpendingDashboardEntry: Identifiable, Hashable {
    public var id: String { day + category }
    public let day: String
    public let category: String
    public let amount: Double

    public init(day: String, category: String, amount: Double) {
        self.day = day
        self.category = category
        self.amount = amount
    }

    /// A realistic week: groceries on the weekend, dining on Friday, bills on Monday.
    public static let samples: [SpendingDashboardEntry] = {
        let days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let table: [String: [Double]] = [
            "Groceries": [12.40, 0, 38.90, 8.25, 0, 84.60, 22.10],
            "Dining": [14.50, 22.80, 9.75, 31.20, 68.40, 42.00, 18.60],
            "Transport": [6.80, 6.80, 6.80, 6.80, 24.50, 0, 11.20],
            "Shopping": [0, 49.99, 0, 18.00, 0, 112.30, 0],
            "Bills": [89.00, 0, 0, 0, 15.99, 0, 0],
        ]
        return SpendingDashboardCategory.samples.flatMap { category in
            days.enumerated().map { index, day in
                SpendingDashboardEntry(day: day, category: category.name, amount: table[category.name]?[index] ?? 0)
            }
        }
    }()
}

// MARK: - Spending Dashboard

/// A weekly spending summary built entirely with Swift Charts.
///
/// A donut of categories sits on top with the total in its hole. Tap or drag
/// across a sector (`chartAngleSelection`) and it swells outward while the
/// rest dim, and the headline rolls to that category's amount. Below, a
/// stacked weekly bar chart shares the same selection: pick a day with
/// `chartXSelection` for a rule and a callout, and the headline narrows again.
public struct SpendingDashboard: View {
    let categories: [SpendingDashboardCategory]
    let entries: [SpendingDashboardEntry]
    var title: String
    var currencyCode: String
    private var externalCategory: Binding<String?>?
    private var externalDay: Binding<String?>?

    @State private var internalCategory: String?
    @State private var internalDay: String?
    /// Raw values reported by the charts while a finger is down.
    @State private var rawAngle: Double?
    @State private var rawDay: String?
    /// Whether the current touch began on an already-selected item (tap again to clear).
    @State private var angleTouchToggles = false
    @State private var dayTouchToggles = false
    @State private var appeared = false

    public init(
        categories: [SpendingDashboardCategory] = SpendingDashboardCategory.samples,
        entries: [SpendingDashboardEntry] = SpendingDashboardEntry.samples,
        title: String = "This week",
        currencyCode: String = "USD",
        selectedCategory: Binding<String?>? = nil,
        selectedDay: Binding<String?>? = nil
    ) {
        self.categories = categories
        self.entries = entries
        self.title = title
        self.currencyCode = currencyCode
        self.externalCategory = selectedCategory
        self.externalDay = selectedDay
    }

    // MARK: Selection plumbing

    private var selectedCategory: String? { externalCategory?.wrappedValue ?? internalCategory }
    private var selectedDay: String? { externalDay?.wrappedValue ?? internalDay }

    private func setCategory(_ value: String?) {
        withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
            if let externalCategory { externalCategory.wrappedValue = value } else { internalCategory = value }
        }
    }

    private func setDay(_ value: String?) {
        withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
            if let externalDay { externalDay.wrappedValue = value } else { internalDay = value }
        }
    }

    // MARK: Derived data

    private var days: [String] {
        var seen: [String] = []
        for entry in entries where !seen.contains(entry.day) { seen.append(entry.day) }
        return seen
    }

    private func total(category: String? = nil, day: String? = nil) -> Double {
        entries
            .filter { (category == nil || $0.category == category) && (day == nil || $0.day == day) }
            .reduce(0) { $0 + $1.amount }
    }

    private var categoryTotals: [(category: SpendingDashboardCategory, amount: Double)] {
        categories.map { ($0, total(category: $0.name)) }.filter { $0.amount > 0 }
    }

    private var headlineAmount: Double { total(category: selectedCategory, day: selectedDay) }

    private var headlineLabel: String {
        switch (selectedCategory, selectedDay) {
        case let (category?, day?): "\(category) · \(day)"
        case let (category?, nil): category
        case let (nil, day?): "Spent on \(day)"
        default: "Spent \(title.lowercased())"
        }
    }

    private var shareText: String {
        let week = total()
        guard week > 0, selectedCategory != nil || selectedDay != nil else { return "\(categoryTotals.count) categories" }
        return (headlineAmount / week).formatted(.percent.precision(.fractionLength(0))) + " of total"
    }

    private func category(at angleValue: Double) -> String? {
        var running = 0.0
        for item in categoryTotals {
            running += item.amount
            if angleValue <= running { return item.category.name }
        }
        return categoryTotals.last?.category.name
    }

    private func color(for name: String) -> Color {
        categories.first { $0.name == name }?.color ?? .gray
    }

    private func money(_ value: Double) -> String {
        value.formatted(.currency(code: currencyCode))
    }

    // MARK: Body

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            donut
                .frame(height: 250)
            chips
            bars
        }
        .onAppear {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.8)) { appeared = true }
        }
        .sensoryFeedback(.selection, trigger: selectedCategory)
        .sensoryFeedback(.selection, trigger: selectedDay)
    }

    // MARK: Donut

    private var donut: some View {
        Chart(categoryTotals, id: \.category.name) { item in
            let isSelected = selectedCategory == item.category.name
            let dimmed = selectedCategory != nil && !isSelected
            SectorMark(
                angle: .value("Amount", appeared ? item.amount : 0.0001),
                innerRadius: .ratio(0.64),
                outerRadius: .ratio(isSelected ? 1.0 : 0.9),
                angularInset: 2.5
            )
            .cornerRadius(6)
            .foregroundStyle(item.category.color.gradient)
            .opacity(dimmed ? 0.3 : 1)
            .accessibilityLabel(item.category.name)
            .accessibilityValue(money(item.amount))
        }
        .chartLegend(.hidden)
        .chartAngleSelection(value: $rawAngle)
        .onChange(of: rawAngle) { old, new in
            guard let new, let name = category(at: new) else {
                // Finger lifted: a tap on the selected sector clears it.
                if angleTouchToggles { setCategory(nil) }
                angleTouchToggles = false
                return
            }
            if old == nil { angleTouchToggles = name == selectedCategory } else if name != selectedCategory { angleTouchToggles = false }
            if name != selectedCategory { setCategory(name) }
        }
        .chartBackground { proxy in
            GeometryReader { geometry in
                if let anchor = proxy.plotFrame {
                    let frame = geometry[anchor]
                    center.position(x: frame.midX, y: frame.midY)
                }
            }
        }
    }

    private var center: some View {
        VStack(spacing: 4) {
            Group {
                if let selectedCategory, let match = categories.first(where: { $0.name == selectedCategory }) {
                    Image(systemName: match.systemImage).foregroundStyle(match.color)
                } else {
                    Image(systemName: "creditcard.fill").foregroundStyle(.secondary)
                }
            }
            .font(.system(size: 15, weight: .semibold))
            .contentTransition(.symbolEffect(.replace))

            Text(headlineLabel)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .contentTransition(.interpolate)

            Text(money(headlineAmount))
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(value: headlineAmount))
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(shareText)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
        }
        .frame(width: 150)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    // MARK: Chips

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categoryTotals, id: \.category.name) { item in
                    let isSelected = selectedCategory == item.category.name
                    Button {
                        setCategory(isSelected ? nil : item.category.name)
                    } label: {
                        HStack(spacing: 6) {
                            Circle().fill(item.category.color).frame(width: 8, height: 8)
                            Text(item.category.name).font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .background {
                            Capsule().fill(isSelected ? AnyShapeStyle(item.category.color.gradient) : AnyShapeStyle(Color.primary.opacity(0.06)))
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(item.category.name), \(money(item.amount))")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .scrollClipDisabled()
    }

    // MARK: Weekly bars

    private var bars: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Daily spending")
                .font(.subheadline.weight(.semibold))

            Chart {
                if let selectedDay {
                    RuleMark(x: .value("Day", selectedDay))
                        .foregroundStyle(Color.primary.opacity(0.12))
                        .lineStyle(StrokeStyle(lineWidth: 24, lineCap: .round))
                        .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            dayCallout(selectedDay)
                        }
                }
                ForEach(entries) { entry in
                    let dimmedByCategory = selectedCategory != nil && selectedCategory != entry.category
                    let dimmedByDay = selectedDay != nil && selectedDay != entry.day
                    BarMark(
                        x: .value("Day", entry.day),
                        y: .value("Spent", appeared ? entry.amount : 0),
                        width: .ratio(0.55)
                    )
                    .foregroundStyle(color(for: entry.category).gradient)
                    .opacity(dimmedByCategory || dimmedByDay ? 0.22 : 1)
                    .cornerRadius(3)
                }
            }
            .chartXScale(domain: days)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine().foregroundStyle(Color.primary.opacity(0.07))
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text(amount, format: .currency(code: currencyCode).precision(.fractionLength(0)))
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: days) { value in
                    AxisValueLabel {
                        if let day = value.as(String.self) {
                            Text(day)
                                .fontWeight(selectedDay == day ? .bold : .regular)
                                .foregroundStyle(selectedDay == day ? Color.primary : Color.secondary)
                        }
                    }
                }
            }
            .chartLegend(.hidden)
            .chartXSelection(value: $rawDay)
            .onChange(of: rawDay) { old, new in
                guard let new else {
                    if dayTouchToggles { setDay(nil) }
                    dayTouchToggles = false
                    return
                }
                if old == nil { dayTouchToggles = new == selectedDay } else if new != selectedDay { dayTouchToggles = false }
                if new != selectedDay { setDay(new) }
            }
            .padding(.top, 30)
            .frame(height: 190)
        }
    }

    private func dayCallout(_ day: String) -> some View {
        let amount = total(category: selectedCategory, day: day)
        return VStack(spacing: 1) {
            Text(day).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            Text(money(amount))
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .contentTransition(.numericText(value: amount))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .shadow(color: .black.opacity(0.1), radius: 6, y: 3)
    }
}

// MARK: - Preview

#Preview("Spending Dashboard") {
    ScrollView {
        VStack(alignment: .leading, spacing: 4) {
            Text("Nov 24 – Nov 30").font(.subheadline).foregroundStyle(.secondary)
            Text("Spending").font(.largeTitle.bold())
            SpendingDashboard()
                .padding(.top, 8)
        }
        .padding(20)
    }
    .background(Color(.systemBackground))
}
