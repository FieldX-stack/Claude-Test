import SwiftUI

/// Round Liquid Glass button used across the app.
struct GlassCircleButton: View {
    let systemName: String
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Soft colour glow taken from the current photo, drifting with tilt.
struct AmbientBackground: View {
    @Environment(PhotoStore.self) private var store
    @Environment(MotionManager.self) private var motion
    let item: PhotoItem?
    @State private var glow: UIImage?

    var body: some View {
        Color.black
            .overlay {
                if let glow {
                    Image(uiImage: glow)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .blur(radius: 30)
                        .scaleEffect(1.35)
                        .offset(x: motion.tilt.width * 28, y: motion.tilt.height * 28)
                        .opacity(0.42)
                        .id(ObjectIdentifier(glow))
                        .transition(.opacity)
                }
            }
            .overlay {
                RadialGradient(colors: [.clear, .black.opacity(0.9)], center: .center, startRadius: 40, endRadius: 650)
            }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .task(id: item?.id) {
                guard let item, let thumb = await store.thumbnail(for: item) else { return }
                let tiny = await Task.detached { thumb.tiny(24) }.value
                withAnimation(.easeInOut(duration: 0.9)) { glow = tiny }
            }
    }
}
