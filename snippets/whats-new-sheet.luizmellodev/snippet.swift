import SwiftUI

// MARK: - Model

/// One row in the "What's New" list.
public struct WhatsNewSheetFeature: Identifiable, Hashable {
    public let id = UUID()
    let symbol: String
    let title: String
    let subtitle: String
    let tint: Color

    public init(symbol: String, title: String, subtitle: String, tint: Color) {
        self.symbol = symbol
        self.title = title
        self.subtitle = subtitle
        self.tint = tint
    }

    public static let samples: [WhatsNewSheetFeature] = [
        WhatsNewSheetFeature(
            symbol: "target",
            title: "Reading Goals",
            subtitle: "Set a daily page target and keep your streak alive from the Home Screen widget.",
            tint: .green
        ),
        WhatsNewSheetFeature(
            symbol: "highlighter",
            title: "Smart Highlights",
            subtitle: "Highlights sync across your devices and turn into review cards automatically.",
            tint: .orange
        ),
        WhatsNewSheetFeature(
            symbol: "arrow.down.circle.fill",
            title: "Offline Library",
            subtitle: "Download whole collections for flights and commutes. No connection needed.",
            tint: .blue
        ),
        WhatsNewSheetFeature(
            symbol: "person.2.fill",
            title: "Shared Shelves",
            subtitle: "Invite friends to a shelf and see what everyone is reading this week.",
            tint: .pink
        ),
    ]
}

// MARK: - Sheet

/// An Apple-style "What's New" screen meant to be shown in a sheet.
///
/// On appear the app icon springs in with a twist and a symbol bounce, the title
/// fades up, then each feature row reveals in sequence: its icon pops first and its
/// text slides in a beat later, with a light haptic per row. Continue dismisses.
/// With Reduce Motion on, everything is shown at once.
public struct WhatsNewSheet: View {
    let appName: String
    let version: String
    let appSymbol: String
    let appColors: [Color]
    let features: [WhatsNewSheetFeature]
    var buttonTitle: String
    let onContinue: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var iconIn = false
    @State private var titleIn = false
    @State private var revealed = 0
    @State private var buttonIn = false
    @State private var iconBounce = 0
    @State private var continueTick = 0

    public init(
        appName: String = "Margins",
        version: String = "3.0",
        appSymbol: String = "books.vertical.fill",
        appColors: [Color] = [Color(red: 1.0, green: 0.6, blue: 0.26), Color(red: 0.93, green: 0.28, blue: 0.32)],
        features: [WhatsNewSheetFeature] = WhatsNewSheetFeature.samples,
        buttonTitle: String = "Continue",
        onContinue: @escaping () -> Void = {}
    ) {
        self.appName = appName
        self.version = version
        self.appSymbol = appSymbol
        self.appColors = appColors.isEmpty ? [.accentColor] : appColors
        self.features = features
        self.buttonTitle = buttonTitle
        self.onContinue = onContinue
    }

    private var accent: Color { appColors.last ?? .accentColor }

    public var body: some View {
        ScrollView {
            VStack(spacing: 40) {
                header
                VStack(alignment: .leading, spacing: 28) {
                    ForEach(features.indices, id: \.self) { index in
                        WhatsNewSheetRow(feature: features[index], isShown: revealed > index)
                    }
                }
                .padding(.horizontal, 8)
            }
            .padding(.horizontal, 28)
            .padding(.top, 48)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { continueButton }
        .background(Color(.systemBackground))
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: revealed)
        .sensoryFeedback(.impact(weight: .medium), trigger: continueTick)
        .task { await playIntro() }
    }

    // MARK: Sections

    private var header: some View {
        VStack(spacing: 18) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: appColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay {
                    // Glassy top highlight, like a real app icon.
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(LinearGradient(colors: [.white.opacity(0.35), .clear], startPoint: .top, endPoint: .center))
                }
                .overlay {
                    Image(systemName: appSymbol)
                        .font(.system(size: 42, weight: .semibold))
                        .foregroundStyle(.white)
                        .symbolEffect(.bounce, value: iconBounce)
                }
                .frame(width: 92, height: 92)
                .shadow(color: (appColors.first ?? accent).opacity(0.4), radius: 18, y: 10)
                .scaleEffect(iconIn ? 1 : 0.3)
                .rotationEffect(.degrees(iconIn ? 0 : -24))
                .opacity(iconIn ? 1 : 0)
                .accessibilityHidden(true)

            VStack(spacing: 10) {
                Text("What's New in\n\(Text(appName).foregroundStyle(LinearGradient(colors: appColors, startPoint: .leading, endPoint: .trailing)))")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)

                Text("Version \(version)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(accent.opacity(0.12)))
            }
            .offset(y: titleIn ? 0 : 12)
            .opacity(titleIn ? 1 : 0)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
    }

    private var continueButton: some View {
        Button {
            continueTick += 1
            onContinue()
            dismiss()
        } label: {
            Text(buttonTitle)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(accent.gradient))
        }
        .buttonStyle(WhatsNewSheetPressStyle())
        .padding(.horizontal, 28)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Color(.systemBackground).opacity(0.94))
        .offset(y: buttonIn ? 0 : 30)
        .opacity(buttonIn ? 1 : 0)
    }

    // MARK: Logic

    private func playIntro() async {
        guard !iconIn else { return }
        if reduceMotion {
            iconIn = true; titleIn = true; revealed = features.count; buttonIn = true
            return
        }
        try? await Task.sleep(for: .milliseconds(150))
        withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) { iconIn = true }
        try? await Task.sleep(for: .milliseconds(320))
        iconBounce += 1
        withAnimation(.smooth(duration: 0.5)) { titleIn = true }
        try? await Task.sleep(for: .milliseconds(200))
        for index in features.indices {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) { revealed = index + 1 }
            try? await Task.sleep(for: .milliseconds(140))
        }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { buttonIn = true }
    }
}

// MARK: - Row

private struct WhatsNewSheetRow: View {
    let feature: WhatsNewSheetFeature
    let isShown: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            Image(systemName: feature.symbol)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(feature.tint.gradient)
                .frame(width: 44, height: 44)
                .scaleEffect(isShown ? 1 : 0.2)
                .opacity(isShown ? 1 : 0)
                .symbolEffect(.bounce, value: isShown)
                .animation(.spring(response: 0.45, dampingFraction: 0.55), value: isShown)

            VStack(alignment: .leading, spacing: 3) {
                Text(feature.title)
                    .font(.headline)
                Text(feature.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .offset(x: isShown ? 0 : 28)
            .opacity(isShown ? 1 : 0)
            .animation(.spring(response: 0.5, dampingFraction: 0.82).delay(isShown ? 0.07 : 0), value: isShown)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct WhatsNewSheetPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Presentation

public extension View {
    /// Presents a `WhatsNewSheet` as a large sheet.
    func whatsNewSheet(
        isPresented: Binding<Bool>,
        appName: String = "Margins",
        version: String = "3.0",
        appSymbol: String = "books.vertical.fill",
        features: [WhatsNewSheetFeature] = WhatsNewSheetFeature.samples,
        onContinue: @escaping () -> Void = {}
    ) -> some View {
        sheet(isPresented: isPresented) {
            WhatsNewSheet(appName: appName, version: version, appSymbol: appSymbol, features: features, onContinue: onContinue)
                .presentationDetents([.large])
                .presentationCornerRadius(32)
        }
    }
}

// MARK: - Preview

#Preview("What's New Sheet") {
    @Previewable @State var isPresented = true
    Button("Show What's New") { isPresented = true }
        .whatsNewSheet(isPresented: $isPresented)
}
