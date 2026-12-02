import SwiftUI

/// The curved, rotating wall of photos. Cards fan out from the centre like
/// record sleeves in a crate; the side cards turn toward you and grow
/// slightly, which gives the concave "wheel" look.
struct WheelView: View {
    @Environment(PhotoStore.self) private var store
    @Environment(MotionManager.self) private var motion
    let physics: WheelPhysics
    let zoomNamespace: Namespace.ID
    var onOpen: (PhotoItem) -> Void

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let cardH = min(size.height * 0.6, size.width * 0.62, 320)
            let cardW = cardH * 0.82
            let spacing = cardW * 0.55
            let items = store.items
            let tilt = motion.tilt

            ZStack {
                ForEach(visibleIndices(count: items.count), id: \.self) { index in
                    let item = items[index]
                    let rel = physics.rel(of: index)
                    WheelSlot(
                        item: item,
                        rel: rel,
                        cardSize: CGSize(width: cardW, height: cardH),
                        tilt: tilt,
                        namespace: zoomNamespace
                    )
                    .zIndex(-abs(rel))
                    .onTapGesture {
                        if abs(rel) < 0.35 {
                            onOpen(item)
                        } else {
                            physics.focus(on: index)
                        }
                    }
                }
            }
            .frame(width: size.width, height: size.height)
            .offset(y: size.height * 0.04)
            // Whole-wheel parallax as you tilt the phone
            .rotation3DEffect(.degrees(Double(tilt.height) * 7), axis: (x: 1, y: 0, z: 0), perspective: 0.4)
            .rotation3DEffect(.degrees(Double(tilt.width) * -9), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        if !physics.isDragging { physics.beginDrag() }
                        physics.updateDrag(translation: value.translation.width, spacing: spacing)
                    }
                    .onEnded { value in
                        physics.endDrag(velocity: value.velocity.width, spacing: spacing)
                    }
            )
        }
    }

    private func visibleIndices(count n: Int) -> [Int] {
        guard n > 0 else { return [] }
        if n <= 19 { return Array(0..<n) }
        let center = Int(physics.position.rounded())
        return (-9...9).map { ((center + $0) % n + n) % n }
    }
}

private struct WheelSlot: View {
    let item: PhotoItem
    let rel: Double
    let cardSize: CGSize
    let tilt: CGSize
    let namespace: Namespace.ID

    var body: some View {
        let t = tanh(rel * 1.5)
        let angle = -66.0 * t
        let x = CGFloat(t) * cardSize.width * 0.66 + CGFloat(rel) * cardSize.width * 0.22
        let depth = min(abs(rel), 9)
        let focus = max(0, 1 - abs(rel))
        let scale = 1.0 + 0.045 * depth + 0.06 * focus

        ThumbCover(
            item: item,
            size: cardSize,
            tilt: tilt,
            shine: 0.5 - t * 0.9 + Double(tilt.width) * 0.6,
            glare: 0.35 + 0.65 * focus,
            cornerRadius: 3
        )
        .overlay {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color.black.opacity(min(depth * 0.1, 0.45)))
                .allowsHitTesting(false)
        }
        .matchedTransitionSource(id: item.id, in: namespace)
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), anchor: .center, perspective: 0.55)
        .scaleEffect(scale)
        .offset(x: x)
    }
}
