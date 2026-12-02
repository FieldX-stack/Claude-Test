import SwiftUI
import UIKit

/// Full-resolution, swipeable, pinch/double-tap zoomable viewer.
struct FullResViewer: View {
    let items: [PhotoItem]
    @Environment(\.dismiss) private var dismiss
    @Environment(PhotoStore.self) private var store
    @State private var selection: UUID
    @State private var chrome = true

    init(items: [PhotoItem], startID: UUID) {
        self.items = items
        _selection = State(initialValue: startID)
    }

    private var currentItem: PhotoItem? { items.first { $0.id == selection } }
    private var currentIndex: Int { items.firstIndex { $0.id == selection } ?? 0 }

    var body: some View {
        TabView(selection: $selection) {
            ForEach(items) { item in
                ZoomablePhoto(item: item) {
                    withAnimation(.easeInOut(duration: 0.2)) { chrome.toggle() }
                }
                .tag(item.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(Color.black)
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            if chrome { topBar.transition(.opacity) }
        }
        .overlay(alignment: .bottom) {
            if chrome, let item = currentItem { infoBar(item).transition(.opacity) }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }

    private var topBar: some View {
        GlassEffectContainer(spacing: 20) {
            HStack {
                GlassCircleButton(systemName: "xmark") { dismiss() }
                Spacer()
                Text("\(currentIndex + 1) / \(items.count)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .glassEffect(.regular, in: .capsule)
                Spacer()
                if let item = currentItem {
                    ShareLink(item: store.url(for: item)) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .glassEffect(.regular.interactive(), in: .circle)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    private func infoBar(_ item: PhotoItem) -> some View {
        HStack(spacing: 14) {
            Label(item.shortDate, systemImage: "calendar")
            Text("\(item.pixelWidth) × \(item.pixelHeight)").monospacedDigit()
            Label(item.mood.title, systemImage: item.mood.symbol)
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .frame(height: 44)
        .glassEffect(.regular, in: .capsule)
        .padding(.bottom, 12)
    }
}

/// Shows the thumbnail immediately, then swaps in the full-resolution decode.
private struct ZoomablePhoto: View {
    @Environment(PhotoStore.self) private var store
    let item: PhotoItem
    var onSingleTap: () -> Void
    @State private var image: UIImage?

    var body: some View {
        ZoomableScrollView(image: image, onSingleTap: onSingleTap)
            .task(id: item.id) {
                if image == nil {
                    if let cached = store.cachedThumbnail(for: item) {
                        image = cached
                    } else {
                        image = await store.thumbnail(for: item)
                    }
                }
                let longest = max(item.pixelWidth, item.pixelHeight)
                let maxPixel = longest > 0 ? min(longest, 5712) : 4096
                if let full = await store.fullImage(for: item, maxPixel: maxPixel) {
                    image = full
                }
            }
            .onDisappear { image = nil }
    }
}

private struct ZoomableScrollView: UIViewRepresentable {
    let image: UIImage?
    var onSingleTap: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> CenteringScrollView {
        let scrollView = CenteringScrollView()
        scrollView.delegate = context.coordinator
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 6
        scrollView.showsVerticalScrollIndicator = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.decelerationRate = .fast
        scrollView.backgroundColor = .clear

        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.doubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)

        let singleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.singleTap(_:)))
        singleTap.require(toFail: doubleTap)
        scrollView.addGestureRecognizer(singleTap)

        context.coordinator.scrollView = scrollView
        return scrollView
    }

    func updateUIView(_ scrollView: CenteringScrollView, context: Context) {
        context.coordinator.onSingleTap = onSingleTap
        if scrollView.imageView.image !== image {
            scrollView.imageView.image = image
            scrollView.setNeedsLayout()
        }
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var scrollView: CenteringScrollView?
        var onSingleTap: () -> Void = {}

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            (scrollView as? CenteringScrollView)?.imageView
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            (scrollView as? CenteringScrollView)?.centerContent()
        }

        @objc func singleTap(_ recognizer: UITapGestureRecognizer) {
            onSingleTap()
        }

        @objc func doubleTap(_ recognizer: UITapGestureRecognizer) {
            guard let scrollView else { return }
            if scrollView.zoomScale > scrollView.minimumZoomScale + 0.01 {
                scrollView.setZoomScale(scrollView.minimumZoomScale, animated: true)
            } else {
                let point = recognizer.location(in: scrollView.imageView)
                let scale: CGFloat = 3
                let size = CGSize(width: scrollView.bounds.width / scale, height: scrollView.bounds.height / scale)
                let rect = CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2,
                                  width: size.width, height: size.height)
                scrollView.zoom(to: rect, animated: true)
            }
        }
    }
}

final class CenteringScrollView: UIScrollView {
    let imageView = UIImageView()
    private var lastBounds: CGSize = .zero
    private var lastAspect: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        addSubview(imageView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let image = imageView.image, image.size.width > 0, image.size.height > 0,
              bounds.width > 0, bounds.height > 0 else { return }
        let aspect = image.size.width / image.size.height
        if bounds.size != lastBounds || abs(aspect - lastAspect) > 0.001 {
            lastBounds = bounds.size
            lastAspect = aspect
            zoomScale = 1
            let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
            let fitted = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            imageView.frame = CGRect(origin: .zero, size: fitted)
            contentSize = fitted
        }
        centerContent()
    }

    func centerContent() {
        let w = imageView.frame.width
        let h = imageView.frame.height
        let inset = UIEdgeInsets(
            top: max(0, (bounds.height - h) / 2),
            left: max(0, (bounds.width - w) / 2),
            bottom: max(0, (bounds.height - h) / 2),
            right: max(0, (bounds.width - w) / 2)
        )
        if contentInset != inset { contentInset = inset }
    }
}
