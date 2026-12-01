import SwiftUI
import Charts

// MARK: - Model

/// The time window a `HealthTrendChart` shows.
public enum HealthTrendRange: String, CaseIterable, Identifiable, Hashable {
    case week = "W"
    case month = "M"
    case year = "Y"

    public var id: String { rawValue }

    var title: String {
        switch self {
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        }
    }

    var caption: String {
        switch self {
        case .week: "Daily average, last 7 days"
        case .month: "Daily average, last 30 days"
        case .year: "Monthly average, last 12 months"
        }
    }
}

/// One reading: a date and its value.
public struct HealthTrendSample: Identifiable, Hashable {
    public var id: Date { date }
    public let date: Date
    public let value: Double

    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }

    /// Resting heart rate (BPM) for each range, generated deterministically
    /// around a slow fitness improvement so every range tells the same story.
    public static let samples: [HealthTrendRange: [HealthTrendSample]] = {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        func series(count: Int, component: Calendar.Component, base: Double, drift: Double, wobble: Double) -> [HealthTrendSample] {
            (0..<count).map { index in
                let back = count - 1 - index
                let date = calendar.date(byAdding: component, value: -back, to: today) ?? today
                let t = Double(index)
                let value = base - drift * t / Double(max(count - 1, 1))
                    + wobble * sin(t * 1.7) + wobble * 0.6 * cos(t * 0.63 + 1)
                return HealthTrendSample(date: date, value: (value * 10).rounded() / 10)
            }
        }

        return [
            .week: series(count: 7, component: .day, base: 62, drift: 3, wobble: 1.6),
            .month: series(count: 30, component: .day, base: 64, drift: 5, wobble: 1.8),
            .year: series(count: 12, component: .month, base: 69, drift: 9, wobble: 1.1),
        ]
    }()
}

// MARK: - Health Trend Chart

/// A Health-app style trend card built with Swift Charts.
///
/// A smooth `LineMark` rides on a gradient `AreaMark`. Drag across it to scrub
/// (`chartXSelection`): a rule and a point snap to the nearest reading with
/// a bubble showing its value and date, ticking a haptic per reading. The
/// Week / Month / Year switch regrows the line from the baseline into the
/// new data while the axis relabels, and the headline rolls between values.
public struct HealthTrendChart: View {
    let data: [HealthTrendRange: [HealthTrendSample]]
    var title: String
    var unit: String
    var systemImage: String
    var tint: Color
    private var externalRange: Binding<HealthTrendRange>?
    private var externalSelection: Binding<Date?>?

    @State private var internalRange: HealthTrendRange = .week
    @State private var internalSelection: Date?
    /// 0…1 height of the line; animates up after each range switch.
    @State private var reveal: Double = 0

    public init(
        data: [HealthTrendRange: [HealthTrendSample]] = HealthTrendSample.samples,
        title: String = "Resting Heart Rate",
        unit: String = "BPM",
        systemImage: String = "heart.fill",
        tint: Color = Color(red: 1.0, green: 0.22, blue: 0.37),
        range: Binding<HealthTrendRange>? = nil,
        selection: Binding<Date?>? = nil
    ) {
        self.data = data
        self.title = title
        self.unit = unit
        self.systemImage = systemImage
        self.tint = tint
        self.externalRange = range
        self.externalSelection = selection
    }

    // MARK: State plumbing

    private var range: HealthTrendRange { externalRange?.wrappedValue ?? internalRange }

    private var rangeBinding: Binding<HealthTrendRange> {
        Binding(
            get: { range },
            set: { new in
                if let externalRange { externalRange.wrappedValue = new } else { internalRange = new }
            }
        )
    }

    private var rawSelection: Date? { externalSelection?.wrappedValue ?? internalSelection }

    private var selectionBinding: Binding<Date?> {
        Binding(
            get: { rawSelection },
            set: { new in
                if let externalSelection { externalSelection.wrappedValue = new } else { internalSelection = new }
            }
        )
    }

    // MARK: Derived data

    private var samples: [HealthTrendSample] { data[range] ?? [] }

    /// The reading nearest to wherever the finger (or binding) points.
    private var selected: HealthTrendSample? {
        guard let rawSelection else { return nil }
        return samples.min { abs($0.date.timeIntervalSince(rawSelection)) < abs($1.date.timeIntervalSince(rawSelection)) }
    }

    private var average: Double {
        samples.isEmpty ? 0 : samples.map(\.value).reduce(0, +) / Double(samples.count)
    }

    private var yDomain: ClosedRange<Double> {
        let values = samples.map(\.value)
        let low = (values.min() ?? 0) - 4
        let high = (values.max() ?? 1) + 3
        return low.rounded(.down)...high.rounded(.up)
    }

    private func shown(_ value: Double) -> Double {
        yDomain.lowerBound + (value - yDomain.lowerBound) * reveal
    }

    private var headlineValue: Double { selected?.value ?? average }

    private var headlineCaption: String {
        if let selected { return dateLabel(selected.date, long: true) }
        return range.caption
    }

    private var xUnit: Calendar.Component { range == .year ? .month : .day }

    private func dateLabel(_ date: Date, long: Bool = false) -> String {
        switch range {
        case .week: date.formatted(long ? .dateTime.weekday(.wide).month().day() : .dateTime.weekday(.abbreviated))
        case .month: date.formatted(.dateTime.month(.abbreviated).day())
        case .year: date.formatted(long ? .dateTime.month(.wide).year() : .dateTime.month(.narrow))
        }
    }

    // MARK: Body

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Range", selection: rangeBinding.animation(.snappy)) {
                ForEach(HealthTrendRange.allCases) { range in
                    Text(range.title).tag(range)
                }
            }
            .pickerStyle(.segmented)

            header
            chart
                .frame(height: 230)
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onAppear(perform: regrow)
        .onChange(of: range) { regrow() }
        .sensoryFeedback(.selection, trigger: selected?.date)
        .sensoryFeedback(.impact(weight: .light), trigger: range)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .symbolEffect(.pulse, options: .repeat(.continuous))

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(headlineValue.formatted(.number.precision(.fractionLength(0))))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: headlineValue))
                Text(unit)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .animation(.snappy, value: headlineValue)

            Text(headlineCaption)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .contentTransition(.interpolate)
                .animation(.snappy, value: headlineCaption)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Chart

    private var chart: some View {
        Chart {
            ForEach(samples) { sample in
                AreaMark(
                    x: .value("Date", sample.date, unit: xUnit),
                    yStart: .value("Base", yDomain.lowerBound),
                    yEnd: .value(unit, shown(sample.value))
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(colors: [tint.opacity(0.32), tint.opacity(0.02)], startPoint: .top, endPoint: .bottom)
                )

                LineMark(
                    x: .value("Date", sample.date, unit: xUnit),
                    y: .value(unit, shown(sample.value))
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .foregroundStyle(tint)
            }

            if let selected {
                RuleMark(x: .value("Date", selected.date, unit: xUnit))
                    .foregroundStyle(tint.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                    .annotation(position: .top, spacing: 6, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        bubble(for: selected)
                    }

                PointMark(
                    x: .value("Date", selected.date, unit: xUnit),
                    y: .value(unit, shown(selected.value))
                )
                .symbol {
                    Circle()
                        .fill(tint)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().stroke(Color(.secondarySystemGroupedBackground), lineWidth: 2.5))
                        .shadow(color: tint.opacity(0.5), radius: 5)
                }
            }
        }
        .chartYScale(domain: yDomain)
        .chartXAxis {
            switch range {
            case .week:
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                }
            case .month:
                AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                    AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            case .year:
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.narrow), centered: true)
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(Color.primary.opacity(0.07))
                AxisValueLabel()
            }
        }
        .chartXSelection(value: selectionBinding)
        .padding(.top, 34)
        .accessibilityLabel(title)
        .accessibilityValue("\(range.caption), \(Int(average.rounded())) \(unit)")
    }

    private func bubble(for sample: HealthTrendSample) -> some View {
        VStack(spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(sample.value.formatted(.number.precision(.fractionLength(0))))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                Text(unit).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            }
            Text(dateLabel(sample.date, long: range != .week))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(tint.opacity(0.25), lineWidth: 1))
        .shadow(color: .black.opacity(0.1), radius: 6, y: 3)
    }

    /// Drops the line to the baseline and springs it up into the new data.
    /// Runs in `onChange` (before the frame renders) so the new data never flashes at full height.
    private func regrow() {
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { reveal = 0 }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(30))
            withAnimation(.spring(response: 0.7, dampingFraction: 0.78)) { reveal = 1 }
        }
    }
}

// MARK: - Preview

#Preview("Health Trend Chart") {
    ScrollView {
        HealthTrendChart()
            .padding(16)
    }
    .background(Color(.systemGroupedBackground))
}
