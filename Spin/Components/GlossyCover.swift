import SwiftUI

/// A photo printed on a glossy sleeve: the picture shifts inside its frame
/// (parallax) and a light band + soft specular spot slide across it as the
/// phone tilts (glare).
struct GlossyCover: View {
    let image: UIImage?
    let size: CGSize
    var tilt: CGSize = .zero
    /// Horizontal position of the glare band, 0...1 (can go beyond for off-card).
    var shine: Double = 0.5
    /// 0 = no glare, 1 = full.
    var glare: Double = 1
    var cornerRadius: CGFloat = 4
    var shadow: Bool = false
    var parallax: CGFloat = 9

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            Color(white: 0.13)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(1 + parallax * 2.4 / max(min(size.width, size.height), 1))
                    .offset(x: -tilt.width * parallax, y: -tilt.height * parallax)
            }
            if glare > 0.01 {
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0), location: 0.32),
                        .init(color: .white.opacity(0.6), location: 0.5),
                        .init(color: .white.opacity(0), location: 0.68)
                    ],
                    startPoint: UnitPoint(x: shine - 0.75, y: -0.25 + tilt.height * 0.35),
                    endPoint: UnitPoint(x: shine + 0.75, y: 1.25 + tilt.height * 0.35)
                )
                .blendMode(.plusLighter)
                .opacity(0.45 * glare)

                RadialGradient(
                    colors: [.white.opacity(0.22 * glare), .clear],
                    center: UnitPoint(x: 0.5 + tilt.width * 0.6, y: 0.25 + tilt.height * 0.6),
                    startRadius: 0,
                    endRadius: max(size.width, size.height) * 0.7
                )
                .blendMode(.plusLighter)
            }
        }
        .frame(width: size.width, height: size.height)
        .compositingGroup()
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.04)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 0.8
            )
        }
        .modifier(OptionalShadow(enabled: shadow))
    }
}

private struct OptionalShadow: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled {
            content.shadow(color: .black.opacity(0.55), radius: 18, y: 10)
        } else {
            content
        }
    }
}

/// GlossyCover that loads a stored photo's thumbnail (or uses a provided full image).
struct ThumbCover: View {
    @Environment(PhotoStore.self) private var store
    let item: PhotoItem
    let size: CGSize
    var tilt: CGSize = .zero
    var shine: Double = 0.5
    var glare: Double = 1
    var cornerRadius: CGFloat = 4
    var shadow: Bool = false
    var fullImage: UIImage? = nil

    @State private var thumb: UIImage?

    var body: some View {
        GlossyCover(
            image: fullImage ?? store.cachedThumbnail(for: item) ?? thumb,
            size: size,
            tilt: tilt,
            shine: shine,
            glare: glare,
            cornerRadius: cornerRadius,
            shadow: shadow
        )
        .task(id: item.id) {
            thumb = await store.thumbnail(for: item)
        }
    }
}
