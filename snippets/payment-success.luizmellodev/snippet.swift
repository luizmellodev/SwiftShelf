import SwiftUI

// MARK: - Model

/// One line on the checkout summary.
public struct PaymentSuccessLineItem: Identifiable, Hashable {
    public let id: String
    public var name: String
    public var detail: String
    public var quantity: Int
    public var unitPrice: Double
    public var systemImage: String
    public var tint: Color

    public init(id: String, name: String, detail: String, quantity: Int = 1, unitPrice: Double, systemImage: String, tint: Color) {
        self.id = id
        self.name = name
        self.detail = detail
        self.quantity = quantity
        self.unitPrice = unitPrice
        self.systemImage = systemImage
        self.tint = tint
    }

    public var total: Double { Double(quantity) * unitPrice }

    public static let samples: [PaymentSuccessLineItem] = [
        PaymentSuccessLineItem(id: "guji", name: "Ethiopia Guji, 340g", detail: "Whole bean · Light roast",
                               unitPrice: 19.50, systemImage: "leaf.fill", tint: Color(red: 0.3, green: 0.62, blue: 0.4)),
        PaymentSuccessLineItem(id: "dripper", name: "Ceramic Pour-Over", detail: "Matte charcoal",
                               unitPrice: 24.00, systemImage: "cup.and.saucer.fill", tint: Color(red: 0.62, green: 0.42, blue: 0.3)),
        PaymentSuccessLineItem(id: "filters", name: "Paper Filters", detail: "Size 02 · Pack of 100", quantity: 2,
                               unitPrice: 4.25, systemImage: "square.stack.3d.up.fill", tint: Color(red: 0.45, green: 0.5, blue: 0.62))
    ]
}

// MARK: - Payment Success Checkout

/// A checkout summary whose pay button tells the whole story of the payment.
///
/// The full-width capsule squeezes into a circle with a spinner while `onPay`
/// runs, then turns green and draws a checkmark with a trimmed stroke, a ripple
/// and a burst of dots. A receipt card slides up from behind the button and
/// counts its amount up with `numericText`.
public struct PaymentSuccessCheckout: View {
    let merchant: String
    let merchantImage: String
    let items: [PaymentSuccessLineItem]
    var shipping: Double
    var taxRate: Double
    var paymentMethod: String
    var currencyCode: String
    var accent: Color
    var trigger: Int
    let onPay: () async -> Void

    private enum Phase { case idle, processing, success }

    @State private var phase: Phase = .idle
    @State private var showReceipt = false
    @State private var shownAmount: Double = 0
    @State private var burst = false
    @State private var payTaps = 0
    @State private var trackWidth: CGFloat = 0

    private let buttonHeight: CGFloat = 60
    private let successGreen = Color(red: 0.2, green: 0.74, blue: 0.42)

    /// - Parameters:
    ///   - trigger: change it to start the payment programmatically (values > 0).
    ///   - onPay: the actual payment work; the spinner shows until it returns.
    public init(
        merchant: String = "Northside Coffee Roasters",
        merchantImage: String = "cup.and.saucer.fill",
        items: [PaymentSuccessLineItem] = PaymentSuccessLineItem.samples,
        shipping: Double = 4.90,
        taxRate: Double = 0.08,
        paymentMethod: String = "Card •••• 4242",
        currencyCode: String = "USD",
        accent: Color = Color(red: 0.11, green: 0.12, blue: 0.16),
        trigger: Int = 0,
        onPay: @escaping () async -> Void = { try? await Task.sleep(for: .seconds(1.3)) }
    ) {
        self.merchant = merchant
        self.merchantImage = merchantImage
        self.items = items
        self.shipping = shipping
        self.taxRate = taxRate
        self.paymentMethod = paymentMethod
        self.currencyCode = currencyCode
        self.accent = accent
        self.trigger = trigger
        self.onPay = onPay
    }

    private var subtotal: Double { items.reduce(0) { $0 + $1.total } }
    private var tax: Double { (subtotal * taxRate * 100).rounded() / 100 }
    private var total: Double { subtotal + shipping + tax }
    private var currency: FloatingPointFormatStyle<Double>.Currency { .currency(code: currencyCode) }

    public var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 14) {
                summary
                    .blur(radius: showReceipt ? 8 : 0)
                    .opacity(showReceipt ? 0.35 : 1)
                    .scaleEffect(showReceipt ? 0.95 : 1, anchor: .top)
                    .allowsHitTesting(!showReceipt)
                Spacer(minLength: 0)
                Color.clear.frame(height: buttonHeight)
            }

            if showReceipt {
                receipt
                    .padding(.bottom, buttonHeight + 22)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            payButton
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .sensoryFeedback(.impact(weight: .medium), trigger: payTaps)
        .sensoryFeedback(.success, trigger: phase) { _, new in new == .success }
        .task(id: trigger) {
            guard trigger > 0 else { return }
            await pay()
        }
    }

    // MARK: Summary

    private var summary: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: merchantImage)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Checkout").font(.title2.bold())
                    Text(merchant).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .accessibilityElement(children: .combine)

            VStack(spacing: 0) {
                ForEach(items) { item in
                    HStack(spacing: 12) {
                        Image(systemName: item.systemImage)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(item.tint)
                            .frame(width: 38, height: 38)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(item.tint.opacity(0.14)))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(item.quantity > 1 ? "\(item.detail) · ×\(item.quantity)" : item.detail)
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Text(item.total, format: currency).font(.subheadline).monospacedDigit()
                    }
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .combine)
                    if item.id != items.last?.id { Divider().padding(.leading, 50) }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .background(cardBackground)

            VStack(spacing: 9) {
                row("Subtotal", subtotal)
                row("Shipping", shipping)
                row("Tax", tax)
                Divider()
                HStack {
                    Text("Total").font(.headline)
                    Spacer()
                    Text(total, format: currency).font(.headline).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
            .padding(14)
            .background(cardBackground)

            HStack(spacing: 12) {
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 38, height: 28)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color(.tertiarySystemFill)))
                Text(paymentMethod).font(.subheadline.weight(.medium))
                Spacer()
                Text("Change").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
            .padding(14)
            .background(cardBackground)
            .accessibilityElement(children: .combine)
        }
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(.secondarySystemGroupedBackground))
    }

    private func row(_ title: String, _ value: Double) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value, format: currency).monospacedDigit()
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }

    // MARK: Pay button

    private var payButton: some View {
        let width = phase == .idle ? max(trackWidth, buttonHeight) : buttonHeight
        return Color.clear
            .frame(height: buttonHeight)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { trackWidth = $0 }
            .overlay {
                ZStack {
                    if phase == .success {
                        successRipple.transition(.identity)
                    }
                    Button {
                        Task { await pay() }
                    } label: {
                        ZStack {
                            Capsule().fill(phase == .success ? successGreen : accent)
                            buttonContent
                        }
                        .frame(width: width, height: buttonHeight)
                        .clipShape(Capsule())
                        .shadow(color: (phase == .success ? successGreen : accent).opacity(0.3), radius: 14, y: 8)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(PaymentSuccessPressStyle())
                    .disabled(phase != .idle)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityTitle)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { Task { await pay() } }
    }

    @ViewBuilder
    private var buttonContent: some View {
        switch phase {
        case .idle:
            HStack(spacing: 8) {
                Image(systemName: "lock.fill").font(.system(size: 14, weight: .bold))
                Text("Pay \(total.formatted(currency))")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            .foregroundStyle(.white)
            .lineLimit(1)
            .fixedSize()
            .transition(.blurReplace.combined(with: .scale(0.6)))
        case .processing:
            PaymentSuccessSpinner()
                .frame(width: 26, height: 26)
                .transition(.blurReplace.combined(with: .scale(0.5)))
        case .success:
            PaymentSuccessCheckmarkView()
                .frame(width: 24, height: 24)
                .transition(.scale(0.4).combined(with: .opacity))
        }
    }

    private var accessibilityTitle: String {
        switch phase {
        case .idle: "Pay \(total.formatted(currency))"
        case .processing: "Processing payment"
        case .success: "Payment complete"
        }
    }

    /// Two expanding rings plus a radial burst of dots behind the check.
    private var successRipple: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { i in
                Circle()
                    .stroke(successGreen.opacity(0.55), lineWidth: 2)
                    .frame(width: buttonHeight, height: buttonHeight)
                    .scaleEffect(burst ? 2.8 + CGFloat(i) * 0.6 : 1)
                    .opacity(burst ? 0 : 1)
                    .animation(.easeOut(duration: 1.0).delay(Double(i) * 0.12), value: burst)
            }
            ForEach(0..<14, id: \.self) { i in
                let angle = Double(i) / 14 * 2 * .pi
                let distance: CGFloat = i.isMultiple(of: 2) ? 78 : 62
                Circle()
                    .fill(PaymentSuccessCheckout.burstColors[i % PaymentSuccessCheckout.burstColors.count])
                    .frame(width: i.isMultiple(of: 3) ? 8 : 6)
                    .offset(x: burst ? cos(angle) * distance : 0, y: burst ? sin(angle) * distance : 0)
                    .scaleEffect(burst ? 0.3 : 1)
                    .opacity(burst ? 0 : 1)
                    .animation(.easeOut(duration: 0.85), value: burst)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static let burstColors: [Color] = [
        Color(red: 0.2, green: 0.74, blue: 0.42), Color(red: 1.0, green: 0.76, blue: 0.2),
        Color(red: 0.25, green: 0.6, blue: 1.0), Color(red: 1.0, green: 0.42, blue: 0.4)
    ]

    // MARK: Receipt

    private var receipt: some View {
        VStack(spacing: 6) {
            Text("Payment complete")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(successGreen)
            Text(shownAmount, format: currency)
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(value: shownAmount))
                .accessibilityLabel("Amount \(total.formatted(currency))")
            Text("Paid to \(merchant)")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            PaymentSuccessDashLine()
                .stroke(Color(.separator), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                .frame(height: 1)
                .padding(.vertical, 12)

            VStack(spacing: 10) {
                receiptRow("Reference", "TXN-\(Int(total * 100) % 90000 + 10000)")
                receiptRow("Date", Date.now.formatted(date: .abbreviated, time: .shortened))
                receiptRow("Paid with", paymentMethod)
                receiptRow("Items", "\(items.reduce(0) { $0 + $1.quantity })")
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 24)
        .padding(.bottom, 34)
        .frame(maxWidth: .infinity)
        .background {
            PaymentSuccessReceiptShape()
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: .black.opacity(0.14), radius: 24, y: 12)
        }
        .accessibilityElement(children: .combine)
    }

    private func receiptRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).fontWeight(.medium).monospacedDigit()
        }
        .font(.subheadline)
    }

    // MARK: Logic

    private func pay() async {
        guard phase == .idle else { return }
        payTaps += 1
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { phase = .processing }
        await onPay()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.62)) { phase = .success }
        try? await Task.sleep(for: .seconds(0.08))
        burst = true
        try? await Task.sleep(for: .seconds(0.35))
        withAnimation(.spring(response: 0.55, dampingFraction: 0.8)) { showReceipt = true }
        try? await Task.sleep(for: .seconds(0.25))

        // Count up in eased steps so the digits visibly roll.
        let steps = 16
        for step in 1...steps {
            let f = Double(step) / Double(steps)
            let eased = 1 - pow(1 - f, 3)
            withAnimation(.snappy(duration: 0.14)) {
                shownAmount = step == steps ? total : (total * eased * 100).rounded() / 100
            }
            try? await Task.sleep(for: .seconds(0.05))
        }
    }
}

// MARK: - Pieces

/// A rotating trimmed ring, driven by the timeline so it never stalls.
private struct PaymentSuccessSpinner: View {
    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Circle()
                .trim(from: 0, to: 0.72)
                .stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(t.truncatingRemainder(dividingBy: 0.8) / 0.8 * 360))
        }
    }
}

private struct PaymentSuccessDashLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

/// A checkmark that draws itself with a trimmed stroke.
private struct PaymentSuccessCheckmarkView: View {
    @State private var drawn: CGFloat = 0

    var body: some View {
        PaymentSuccessCheckmarkShape()
            .trim(from: 0, to: drawn)
            .stroke(.white, style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
            .onAppear {
                withAnimation(.easeOut(duration: 0.38).delay(0.12)) { drawn = 1 }
            }
    }
}

private struct PaymentSuccessCheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.54))
            p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.38, y: rect.minY + rect.height * 0.82))
            p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.94, y: rect.minY + rect.height * 0.2))
        }
    }
}

/// A rounded card whose bottom edge is torn into a zigzag, like a printed receipt.
private struct PaymentSuccessReceiptShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius: CGFloat = 20
        let tooth: CGFloat = 8
        let count = max(Int(rect.width / 16), 1)
        let step = rect.width / CGFloat(count)
        return Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
            p.addArc(center: CGPoint(x: rect.minX + radius, y: rect.minY + radius), radius: radius,
                     startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
            p.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
            p.addArc(center: CGPoint(x: rect.maxX - radius, y: rect.minY + radius), radius: radius,
                     startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            for i in stride(from: count, to: 0, by: -1) {
                let x = rect.minX + CGFloat(i) * step
                p.addLine(to: CGPoint(x: x - step / 2, y: rect.maxY - tooth))
                p.addLine(to: CGPoint(x: x - step, y: rect.maxY))
            }
            p.closeSubpath()
        }
    }
}

private struct PaymentSuccessPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

// MARK: - Preview

#Preview("Payment Success") {
    PaymentSuccessCheckout()
}
