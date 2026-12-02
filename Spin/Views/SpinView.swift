import SwiftUI

/// "Enjoy the view": a fanned stack of the chosen photos on one side and a
/// list on the other. The top photo is loaded at high resolution, tilts with
/// the phone and catches the light. Swipe it to flip through; tap it for the
/// full-resolution zoomable viewer.
struct SpinView: View {
    let items: [PhotoItem]
    @Environment(\.dismiss) private var dismiss
    @Environment(PhotoStore.self) private var store
    @Environment(MotionManager.self) private var motion

    @State private var current = 0
    @State private var drag: CGSize = .zero
    @State private var slideshow = false
    @State private var fullImages: [UUID: UIImage] = [:]
    @State private var viewerItem: PhotoItem?
    @State private var appeared = false
    @Namespace private var ns

    private let fan: [Double] = [0, 5, -6, 8, -9]

    private struct StackEntry: Identifiable {
        let item: PhotoItem
        let depth: Int
        var id: UUID { item.id }
    }

    private var stackEntries: [StackEntry] {
        guard !items.isEmpty else { return [] }
        let n = items.count
        return (0..<min(5, n)).map { d in
            StackEntry(item: items[(current + d) % n], depth: d)
        }
    }

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            let box = landscape
                ? CGSize(width: geo.size.width * 0.42, height: geo.size.height * 0.72)
                : CGSize(width: geo.size.width * 0.8, height: geo.size.height * 0.44)
            let layout = landscape
                ? AnyLayout(HStackLayout(spacing: 36))
                : AnyLayout(VStackLayout(spacing: 28))

            layout {
                stack(in: box)
                    .frame(width: box.width, height: box.height)
                list
                    .frame(width: landscape ? min(300, geo.size.width * 0.36) : nil,
                           height: landscape ? box.height : geo.size.height * 0.3)
                    .frame(maxWidth: landscape ? nil : .infinity)
            }
            .padding(.horizontal, 24)
            .padding(.top, landscape ? 40 : 70)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background { AmbientBackground(item: items.isEmpty ? nil : items[current]) }
        .overlay(alignment: .top) { header }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear { appeared = true }
        .task(id: current) { await preload() }
        .task(id: slideshow) {
            guard slideshow else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(4))
                if Task.isCancelled { break }
                withAnimation(.spring(response: 0.6, dampingFraction: 0.85)) { step(1) }
            }
        }
        .onChange(of: viewerItem) { _, item in
            if item != nil { slideshow = false }
        }
        .fullScreenCover(item: $viewerItem) { item in
            FullResViewer(items: items, startID: item.id)
                .navigationTransition(.zoom(sourceID: item.id, in: ns))
                .environment(store)
                .environment(motion)
        }
    }

    // MARK: Header

    private var header: some View {
        ZStack {
            Text("Enjoy the view")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.9))
            GlassEffectContainer(spacing: 20) {
                HStack {
                    GlassCircleButton(systemName: "xmark") { dismiss() }
                    Spacer()
                    Button { slideshow.toggle() } label: {
                        Label(slideshow ? "Pause" : "Slideshow",
                              systemImage: slideshow ? "pause.fill" : "play.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(height: 44)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .capsule)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    // MARK: Stack

    private func stack(in box: CGSize) -> some View {
        ZStack {
            ForEach(stackEntries) { entry in
                stackCard(entry.item, depth: entry.depth, box: box)
                    .zIndex(Double(10 - entry.depth))
            }
        }
    }

    private func stackCard(_ item: PhotoItem, depth: Int, box: CGSize) -> some View {
        let isTop = depth == 0
        let fit = fitted(aspect: item.aspect, in: CGSize(width: box.width * 0.86, height: box.height * 0.92))
        let tilt = isTop ? motion.tilt : .zero
        return ThumbCover(
            item: item,
            size: fit,
            tilt: tilt,
            shine: 0.5 + Double(tilt.width) * 0.9 - Double(drag.width) / 600,
            glare: isTop ? 1 : 0.25,
            cornerRadius: 6,
            shadow: true,
            fullImage: fullImages[item.id]
        )
        .matchedTransitionSource(id: item.id, in: ns)
        .rotation3DEffect(.degrees(Double(tilt.width) * 10), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        .rotation3DEffect(.degrees(Double(-tilt.height) * 8), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        .rotationEffect(.degrees(isTop ? Double(drag.width) / 18 : fan[min(depth, fan.count - 1)]))
        .offset(x: isTop ? drag.width : CGFloat(depth) * 14,
                y: isTop ? drag.height * 0.25 : -CGFloat(depth) * 10)
        .scaleEffect(1 - CGFloat(depth) * 0.05)
        .brightness(-0.08 * Double(depth))
        .offset(y: appeared ? 0 : 500)
        .opacity(appeared ? 1 : 0)
        .animation(.spring(response: 0.7, dampingFraction: 0.78).delay(Double(depth) * 0.06), value: appeared)
        .allowsHitTesting(isTop)
        .onTapGesture { viewerItem = item }
        .gesture(
            DragGesture(minimumDistance: 8)
                .onChanged { drag = $0.translation }
                .onEnded(endDrag)
        )
    }

    // MARK: List

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 6) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        Button {
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { current = index }
                        } label: {
                            row(item, isCurrent: index == current)
                        }
                        .buttonStyle(.plain)
                        .id(item.id)
                    }
                }
                .padding(.vertical, 8)
            }
            .onChange(of: current) { _, value in
                guard items.indices.contains(value) else { return }
                withAnimation(.smooth) { proxy.scrollTo(items[value].id, anchor: .center) }
            }
        }
    }

    private func row(_ item: PhotoItem, isCurrent: Bool) -> some View {
        HStack(spacing: 12) {
            ThumbCover(item: item, size: CGSize(width: 46, height: 46), glare: 0, cornerRadius: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.shortDate)
                    .font(.subheadline.weight(.semibold))
                Text("\(item.mood.title) · \(item.pixelWidth)×\(item.pixelHeight)")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer(minLength: 0)
            if isCurrent {
                Image(systemName: "waveform")
                    .font(.footnote.weight(.semibold))
                    .symbolEffect(.variableColor.iterative, isActive: slideshow)
            }
        }
        .foregroundStyle(.white)
        .padding(8)
        .background {
            if isCurrent {
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.1))
            }
        }
        .contentShape(Rectangle())
    }

    // MARK: Logic

    private func endDrag(_ value: DragGesture.Value) {
        let predicted = value.predictedEndTranslation.width
        withAnimation(.spring(response: 0.5, dampingFraction: 0.82)) {
            if abs(predicted) > 140 { step(predicted < 0 ? 1 : -1) }
            drag = .zero
        }
    }

    private func step(_ delta: Int) {
        guard !items.isEmpty else { return }
        current = (current + delta + items.count) % items.count
    }

    private func fitted(aspect: Double, in box: CGSize) -> CGSize {
        let a = CGFloat(max(aspect, 0.1))
        if box.width / max(box.height, 1) > a {
            return CGSize(width: box.height * a, height: box.height)
        }
        return CGSize(width: box.width, height: box.width / a)
    }

    private func preload() async {
        guard !items.isEmpty else { return }
        let n = items.count
        let wanted = [0, 1].map { items[(current + $0) % n] }
        for item in wanted where fullImages[item.id] == nil {
            if let image = await store.fullImage(for: item, maxPixel: 2200) {
                fullImages[item.id] = image
            }
        }
        let keep = Set((-1...2).map { items[((current + $0) % n + n) % n].id })
        fullImages = fullImages.filter { keep.contains($0.key) }
    }
}
