import SwiftUI
import PhotosUI

struct RootView: View {
    @Environment(PhotoStore.self) private var store
    @Environment(MotionManager.self) private var motion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var physics = WheelPhysics()
    @State private var menuOpen = false
    @State private var showLibrary = false
    @State private var showPicker = false
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var proposal: SetProposal?
    @State private var spinSet: SpinSet?
    @State private var openItem: PhotoItem?
    @AppStorage("setSize") private var setSize = 3
    @AppStorage("autoSpin") private var autoSpin = true
    @Namespace private var zoomNS
    @Namespace private var glassNS

    private var centeredItem: PhotoItem? {
        let items = store.items
        guard !items.isEmpty else { return nil }
        return items[min(physics.centeredIndex, items.count - 1)]
    }

    var body: some View {
        ZStack {
            AmbientBackground(item: centeredItem)

            if store.items.isEmpty {
                EmptyCrateView { showPicker = true }
            } else {
                WheelView(physics: physics, zoomNamespace: zoomNS) { item in
                    openItem = item
                }
                .ignoresSafeArea()
            }

            if menuOpen {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .onTapGesture { closeMenu() }
                    .transition(.opacity)
            }

            topBar

            if let current = proposal {
                SetPickerView(
                    proposal: Binding(get: { proposal ?? current }, set: { proposal = $0 }),
                    onClose: { withAnimation(.smooth) { proposal = nil } },
                    onPlay: playProposal
                )
                .transition(.opacity.combined(with: .scale(scale: 1.04)))
                .zIndex(10)
            }

            if store.isImporting {
                importHUD.zIndex(20)
            }
        }
        .animation(.smooth, value: store.isImporting)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .photosPicker(isPresented: $showPicker, selection: $pickerItems, matching: .images, preferredItemEncoding: .current)
        .onChange(of: pickerItems) { _, newValue in
            guard !newValue.isEmpty else { return }
            let picked = newValue
            pickerItems = []
            Task { await store.importPhotos(picked) }
        }
        .onChange(of: store.items.count, initial: true) { _, n in physics.setCount(n) }
        .onChange(of: autoSpin, initial: true) { _, v in physics.autoSpin = v }
        .onChange(of: reduceMotion, initial: true) { _, r in motion.intensity = r ? 0 : 1 }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active {
                motion.start(); physics.start()
            } else {
                motion.stop(); physics.stop()
            }
        }
        .fullScreenCover(item: $openItem) { item in
            FullResViewer(items: store.items, startID: item.id)
                .navigationTransition(.zoom(sourceID: item.id, in: zoomNS))
                .environment(store)
                .environment(motion)
        }
        .fullScreenCover(item: $spinSet) { set in
            SpinView(items: set.items)
                .environment(store)
                .environment(motion)
        }
        .fullScreenCover(isPresented: $showLibrary) {
            LibraryView { items in
                showLibrary = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    spinSet = SpinSet(items: items)
                }
            }
            .environment(store)
            .environment(motion)
        }
    }

    // MARK: Top bar (Liquid Glass, menu button morphs into the panel)

    private var topBar: some View {
        VStack {
            GlassEffectContainer(spacing: 24) {
                HStack(alignment: .top) {
                    if menuOpen {
                        MoodMenu(
                            setSize: $setSize,
                            autoSpin: $autoSpin,
                            onPick: pick,
                            onAdd: { closeMenu(); showPicker = true },
                            onClose: closeMenu
                        )
                        .glassEffect(.regular, in: .rect(cornerRadius: 30))
                        .glassEffectID("menu", in: glassNS)
                    } else {
                        GlassCircleButton(systemName: "die.face.5") {
                            withAnimation(.bouncy(duration: 0.45)) { menuOpen = true }
                        }
                        .glassEffectID("menu", in: glassNS)
                    }

                    Spacer()

                    GlassCircleButton(systemName: "square.grid.2x2") { showLibrary = true }
                        .glassEffectID("library", in: glassNS)
                }
            }
            .overlay(alignment: .top) {
                if let item = centeredItem, !menuOpen {
                    Text(item.sortDate.formatted(.dateTime.month(.abbreviated).day()).uppercased())
                        .font(.caption.weight(.bold))
                        .tracking(1.6)
                        .foregroundStyle(.white.opacity(0.8))
                        .contentTransition(.numericText())
                        .animation(.smooth, value: item.id)
                        .padding(.top, 14)
                        .allowsHitTesting(false)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    private var importHUD: some View {
        VStack {
            Spacer()
            VStack(spacing: 10) {
                ProgressView(value: Double(store.importDone), total: Double(max(store.importTotal, 1)))
                    .tint(.white)
                Text("Adding \(store.importDone) of \(store.importTotal)")
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
            }
            .padding(18)
            .frame(width: 260)
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
            .padding(.bottom, 24)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: Actions

    private func closeMenu() {
        withAnimation(.bouncy(duration: 0.4)) { menuOpen = false }
    }

    private func pick(_ mood: Mood?) {
        let pool = store.items(for: mood)
        guard !pool.isEmpty else { return }
        let n = max(1, min(setSize, pool.count))
        withAnimation(.smooth(duration: 0.45)) {
            menuOpen = false
            proposal = SetProposal(mood: mood, items: Array(pool.shuffled().prefix(n)))
        }
    }

    private func playProposal() {
        let items = proposal?.items ?? []
        withAnimation(.smooth) { proposal = nil }
        if !items.isEmpty { spinSet = SpinSet(items: items) }
    }
}

struct EmptyCrateView: View {
    @Environment(MotionManager.self) private var motion
    var onAdd: () -> Void

    private let palette: [[Color]] = [
        [Color(red: 0.95, green: 0.55, blue: 0.3), Color(red: 0.55, green: 0.2, blue: 0.25)],
        [Color(red: 0.35, green: 0.5, blue: 0.9), Color(red: 0.15, green: 0.15, blue: 0.4)],
        [Color(red: 1.0, green: 0.85, blue: 0.5), Color(red: 0.85, green: 0.45, blue: 0.3)]
    ]

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                ForEach(0..<3) { i in
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(LinearGradient(colors: palette[i], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 92, height: 92)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.white.opacity(0.2), lineWidth: 0.8))
                        .rotationEffect(.degrees(Double(i - 1) * 12))
                        .offset(x: CGFloat(i - 1) * 34 + motion.tilt.width * CGFloat(6 * (i + 1)),
                                y: CGFloat(abs(i - 1)) * 8)
                        .shadow(color: .black.opacity(0.5), radius: 10, y: 6)
                }
            }
            .frame(height: 124)

            Text("Your crate is empty")
                .font(.title2.bold())
            Text("Add photos from your iPhone to fill the wheel.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center)
            Button(action: onAdd) {
                Label("Add Photos", systemImage: "plus")
                    .font(.headline)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
            .padding(.top, 6)
        }
        .padding(30)
    }
}
