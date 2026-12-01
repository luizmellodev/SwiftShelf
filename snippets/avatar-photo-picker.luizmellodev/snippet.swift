import SwiftUI
import PhotosUI

// MARK: - Model

/// A photo shown by `AvatarPhotoPicker`. Every value has its own identity, so
/// setting a new photo always plays the reveal, even if the pixels match.
public struct AvatarPhotoPickerPhoto: Identifiable, Equatable {
    public let id = UUID()
    public let image: Image

    public init(_ image: Image) { self.image = image }
    public init(uiImage: UIImage) { self.image = Image(uiImage: uiImage) }

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

    /// Code-generated sample photos (gradient scene + SF Symbol) rendered with
    /// `ImageRenderer`, so demos can swap photos without assets or the system picker.
    @MainActor public static let samples: [AvatarPhotoPickerPhoto] = [
        rendered(symbol: "sun.horizon.fill", colors: [Color(red: 1.0, green: 0.62, blue: 0.36), Color(red: 0.93, green: 0.33, blue: 0.42)]),
        rendered(symbol: "figure.surfing", colors: [Color(red: 0.2, green: 0.72, blue: 0.86), Color(red: 0.12, green: 0.36, blue: 0.72)]),
        rendered(symbol: "leaf.fill", colors: [Color(red: 0.48, green: 0.8, blue: 0.46), Color(red: 0.1, green: 0.5, blue: 0.44)]),
    ]

    /// Renders a square "photo" from a gradient and a symbol.
    @MainActor public static func rendered(symbol: String, colors: [Color], side: CGFloat = 360) -> AvatarPhotoPickerPhoto {
        let renderer = ImageRenderer(content: AvatarPhotoPickerSampleArt(symbol: symbol, colors: colors).frame(width: side, height: side))
        renderer.scale = 2
        guard let uiImage = renderer.uiImage else { return AvatarPhotoPickerPhoto(Image(systemName: symbol)) }
        return AvatarPhotoPickerPhoto(uiImage: uiImage)
    }
}

/// The artwork behind `AvatarPhotoPickerPhoto.samples`: a sky gradient, a soft sun and a symbol.
private struct AvatarPhotoPickerSampleArt: View {
    let symbol: String
    let colors: [Color]

    var body: some View {
        ZStack {
            LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(.white.opacity(0.35))
                .frame(width: 150, height: 150)
                .blur(radius: 18)
                .offset(x: 70, y: -80)
            Image(systemName: symbol)
                .font(.system(size: 150, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.18), radius: 16, y: 10)
                .offset(y: 24)
        }
    }
}

/// Loads a picked photo through `Transferable`, downsampled so a 48MP image
/// doesn't sit in memory just to fill a 140pt circle.
struct AvatarPhotoPickerTransfer: Transferable {
    let uiImage: UIImage

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in
            guard let image = UIImage(data: data) else { throw AvatarPhotoPickerError.unreadableImage }
            let longest = max(image.size.width, image.size.height)
            guard longest > 900 else { return AvatarPhotoPickerTransfer(uiImage: image) }
            let scale = 900 / longest
            let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let thumbnail = await image.byPreparingThumbnail(ofSize: target)
            return AvatarPhotoPickerTransfer(uiImage: thumbnail ?? image)
        }
    }
}

enum AvatarPhotoPickerError: Error { case unreadableImage }

// MARK: - Avatar

/// A large profile avatar with a camera badge. Tapping it opens the system
/// `PhotosPicker`; the new photo is revealed over the old one by an iris that
/// grows out of the badge, then a progress ring traces the avatar while it
/// uploads and resolves into a checkmark with a success haptic.
///
/// Set `photo` from code to swap the picture without the picker (same reveal
/// and upload). With no photo, a gradient monogram stands in.
public struct AvatarPhotoPicker: View {
    /// Report progress (0...1) while uploading; return `false` to show a failure.
    public typealias Upload = @MainActor (AvatarPhotoPickerPhoto, _ progress: @escaping @MainActor (Double) -> Void) async -> Bool

    let name: String
    @Binding var photo: AvatarPhotoPickerPhoto?
    var size: CGFloat
    var tint: Color
    var upload: Upload?
    var onUploaded: (AvatarPhotoPickerPhoto) -> Void

    private enum Phase: Equatable { case idle, uploading, done, failed }

    @State private var pickerItem: PhotosPickerItem?
    /// The photo underneath (old one) and on top (being revealed).
    @State private var base: AvatarPhotoPickerPhoto?
    @State private var top: AvatarPhotoPickerPhoto?
    @State private var reveal: CGFloat = 1
    @State private var phase: Phase = .idle
    @State private var progress: Double = 0
    @State private var isLoading = false
    @State private var didAppear = false
    @State private var uploadTask: Task<Void, Never>?

    public init(
        name: String,
        photo: Binding<AvatarPhotoPickerPhoto?>,
        size: CGFloat = 140,
        tint: Color = .accentColor,
        upload: Upload? = nil,
        onUploaded: @escaping (AvatarPhotoPickerPhoto) -> Void = { _ in }
    ) {
        self.name = name
        self._photo = photo
        self.size = size
        self.tint = tint
        self.upload = upload
        self.onUploaded = onUploaded
    }

    private var ringGap: CGFloat { max(size * 0.06, 6) }
    private var ringWidth: CGFloat { max(size * 0.028, 3) }
    private var badgeSize: CGFloat { max(size * 0.26, 30) }
    /// The badge sits on the avatar's edge at 45°, bottom-right.
    private var badgeOffset: CGFloat { size / 2 * 0.7071 }

    public var body: some View {
        PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
            avatar
        }
        .buttonStyle(AvatarPhotoPickerPressStyle())
        .disabled(isLoading)
        .onAppear {
            guard !didAppear else { return }
            didAppear = true
            base = photo
        }
        .onChange(of: photo) { _, new in show(new) }
        // Dismissing the picker leaves the selection nil, so the avatar stays as it was.
        .onChange(of: pickerItem) { _, item in load(item) }
        .sensoryFeedback(.impact(weight: .light), trigger: top?.id)
        .sensoryFeedback(trigger: phase) { _, new in
            switch new {
            case .done: .success
            case .failed: .error
            default: nil
            }
        }
        .accessibilityLabel("Profile photo for \(name)")
        .accessibilityValue(statusText)
        .accessibilityHint("Choose a new photo")
    }

    // MARK: Layers

    private var avatar: some View {
        ZStack {
            Circle()
                .inset(by: ringWidth / 2)
                .stroke(Color.primary.opacity(0.08), lineWidth: ringWidth)
                .opacity(phase == .idle ? 0 : 1)
            Circle()
                .inset(by: ringWidth / 2)
                .trim(from: 0, to: progress)
                .stroke(ringStyle, style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                // The ring only shows while uploading / confirming.
                .opacity(phase == .idle ? 0 : 1)

            face
                .frame(width: size, height: size)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.15), radius: 14, y: 8)
        }
        .frame(width: size + ringGap * 2 + ringWidth * 2, height: size + ringGap * 2 + ringWidth * 2)
        .overlay { badge.offset(x: badgeOffset, y: badgeOffset) }
        .contentShape(Circle())
    }

    private var ringStyle: AnyShapeStyle {
        switch phase {
        case .done: AnyShapeStyle(Color.green)
        case .failed: AnyShapeStyle(Color.red)
        default: AnyShapeStyle(AngularGradient(colors: [tint.opacity(0.5), tint], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(progress, 0.01))))
        }
    }

    private var face: some View {
        ZStack {
            layer(base)
            if let top {
                layer(top)
                    // Settles from a slight zoom as the iris opens.
                    .scaleEffect(1.12 - 0.12 * reveal)
                    .mask { iris(fill: true) }
                    .overlay { iris(fill: false) }
            }
            if isLoading {
                Color.black.opacity(0.3)
                ProgressView().tint(.white)
            }
        }
    }

    @ViewBuilder
    private func layer(_ photo: AvatarPhotoPickerPhoto?) -> some View {
        Group {
            if let photo {
                photo.image.resizable().scaledToFill()
            } else {
                monogram
            }
        }
        .frame(width: size, height: size)
        .clipped()
    }

    /// A circle centered on the badge. The farthest point of the avatar is one
    /// diameter away, so a 2.1× diameter circle fully uncovers it.
    private func iris(fill: Bool) -> some View {
        let diameter = size * 2.1 * max(reveal, 0)
        return Group {
            if fill {
                Circle().fill(.black)
            } else {
                // A bright ripple riding the iris edge, fading as it opens.
                Circle().stroke(.white.opacity(0.9), lineWidth: 3)
                    .opacity(Double(max(0, 1 - reveal)) * 1.4)
            }
        }
        .frame(width: diameter, height: diameter)
        .position(x: size / 2 + badgeOffset, y: size / 2 + badgeOffset)
    }

    private var monogram: some View {
        ZStack {
            LinearGradient(colors: Self.monogramColors(for: name), startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(initials)
                .font(.system(size: size * 0.36, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
        }
    }

    private var badge: some View {
        ZStack {
            Circle().fill(badgeColor)
            Image(systemName: badgeSymbol)
                .font(.system(size: badgeSize * 0.42, weight: .bold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
        }
        .frame(width: badgeSize, height: badgeSize)
        .overlay(Circle().strokeBorder(Color(.systemBackground), lineWidth: 3))
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
        .keyframeAnimator(initialValue: CGFloat(1), trigger: phase == .done) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(1.25, duration: 0.18, spring: .snappy)
                SpringKeyframe(1.0, duration: 0.45, spring: .bouncy)
            }
        }
    }

    private var badgeSymbol: String {
        switch phase {
        case .done: "checkmark"
        case .failed: "exclamationmark"
        case .uploading: "arrow.up"
        case .idle: "camera.fill"
        }
    }

    private var badgeColor: Color {
        switch phase {
        case .done: .green
        case .failed: .red
        default: tint
        }
    }

    private var initials: String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }

    /// A stable gradient per name (the scalar sum doesn't change between launches, unlike `hashValue`).
    private static func monogramColors(for name: String) -> [Color] {
        let palettes: [[Color]] = [
            [Color(red: 1.0, green: 0.55, blue: 0.4), Color(red: 0.9, green: 0.3, blue: 0.4)],
            [Color(red: 0.25, green: 0.75, blue: 0.75), Color(red: 0.15, green: 0.45, blue: 0.75)],
            [Color(red: 0.98, green: 0.72, blue: 0.3), Color(red: 0.95, green: 0.45, blue: 0.25)],
            [Color(red: 0.4, green: 0.6, blue: 1.0), Color(red: 0.25, green: 0.35, blue: 0.85)],
            [Color(red: 0.45, green: 0.8, blue: 0.5), Color(red: 0.15, green: 0.55, blue: 0.45)],
        ]
        let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palettes[sum % palettes.count]
    }

    private var statusText: String {
        switch phase {
        case .uploading: "Uploading, \(Int(progress * 100)) percent"
        case .done: "Photo updated"
        case .failed: "Upload failed"
        case .idle: (top ?? base) == nil ? "No photo" : "Photo set"
        }
    }

    // MARK: Logic

    private func load(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task { @MainActor in
            isLoading = true
            defer {
                isLoading = false
                pickerItem = nil
            }
            guard let transfer = try? await item.loadTransferable(type: AvatarPhotoPickerTransfer.self) else { return }
            let picked = AvatarPhotoPickerPhoto(uiImage: transfer.uiImage)
            photo = picked
            show(picked) // also works with a constant binding; `onChange` dedupes.
        }
    }

    private func show(_ new: AvatarPhotoPickerPhoto?) {
        guard new != (top ?? base) else { return }
        uploadTask?.cancel()

        guard let new else {
            withAnimation(.smooth(duration: 0.35)) {
                base = nil
                top = nil
                phase = .idle
                progress = 0
            }
            return
        }

        // Snap the stage into place: what's on screen becomes the backdrop.
        var snap = Transaction()
        snap.disablesAnimations = true
        withTransaction(snap) {
            if let top { base = top }
            top = new
            reveal = 0
            progress = 0
        }
        withAnimation(.spring(response: 0.75, dampingFraction: 0.86)) { reveal = 1 }
        startUpload(new)
    }

    private func startUpload(_ photo: AvatarPhotoPickerPhoto) {
        uploadTask = Task { @MainActor in
            withAnimation(.easeOut(duration: 0.25)) { phase = .uploading }
            let ok: Bool
            if let upload {
                ok = await upload(photo) { value in
                    withAnimation(.linear(duration: 0.15)) { progress = min(max(value, 0), 1) }
                }
            } else {
                ok = await simulatedUpload()
            }
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                if ok { progress = 1 }
                phase = ok ? .done : .failed
            }
            if ok { onUploaded(photo) }

            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled else { return }
            withAnimation(.smooth(duration: 0.4)) { phase = .idle }
        }
    }

    /// Uneven chunks read like a real network upload.
    private func simulatedUpload() async -> Bool {
        try? await Task.sleep(for: .seconds(0.3))
        for chunk in [0.16, 0.14, 0.24, 0.08, 0.2, 0.18] {
            guard !Task.isCancelled else { return false }
            withAnimation(.easeInOut(duration: 0.2)) { progress = min(progress + chunk, 1) }
            try? await Task.sleep(for: .seconds(0.19))
        }
        return !Task.isCancelled
    }
}

private struct AvatarPhotoPickerPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Preview

#Preview("Avatar Photo Picker") {
    @Previewable @State var photo: AvatarPhotoPickerPhoto?

    VStack(spacing: 24) {
        AvatarPhotoPicker(name: "Maya Okafor", photo: $photo)
        VStack(spacing: 4) {
            Text("Maya Okafor").font(.title2.bold())
            Text("Tap the photo to change it").font(.subheadline).foregroundStyle(.secondary)
        }
        Button("Use sample photo") { photo = AvatarPhotoPickerPhoto.samples.randomElement() }
            .buttonStyle(.bordered)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(.systemBackground))
}
