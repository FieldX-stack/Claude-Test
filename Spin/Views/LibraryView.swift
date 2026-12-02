import SwiftUI
import PhotosUI

/// Right-hand button: every photo in a grid. Tap to open one at full
/// resolution, or Select several (numbered in order) and tap View.
struct LibraryView: View {
    @Environment(PhotoStore.self) private var store
    @Environment(MotionManager.self) private var motion
    @Environment(\.dismiss) private var dismiss
    var onViewSet: ([PhotoItem]) -> Void

    @State private var selecting = false
    @State private var selection: [UUID] = []
    @State private var filter: Mood?
    @State private var viewerItem: PhotoItem?
    @State private var showPicker = false
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var confirmDelete = false
    @Namespace private var ns

    private var filtered: [PhotoItem] {
        Array(store.items(for: filter).reversed())
    }

    private var selectedItems: [PhotoItem] {
        selection.compactMap { id in store.items.first { $0.id == id } }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                filterBar
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 3)], spacing: 3) {
                    ForEach(filtered) { item in
                        GridCell(item: item,
                                 order: selection.firstIndex(of: item.id).map { $0 + 1 },
                                 selecting: selecting)
                            .matchedTransitionSource(id: item.id, in: ns)
                            .onTapGesture {
                                if selecting { toggle(item) } else { viewerItem = item }
                            }
                    }
                }
                .padding(.bottom, 110)

                if store.items.isEmpty {
                    ContentUnavailableView("No photos yet", systemImage: "photo.stack",
                                           description: Text("Tap + to add photos from your library."))
                        .padding(.top, 60)
                }
            }
            .background(Color.black)
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showPicker = true } label: { Image(systemName: "plus") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(selecting ? "Done" : "Select") {
                        withAnimation(.smooth) {
                            selecting.toggle()
                            if !selecting { selection.removeAll() }
                        }
                    }
                    .disabled(store.items.isEmpty)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if selecting { selectionBar }
            }
            .photosPicker(isPresented: $showPicker, selection: $pickerItems, matching: .images, preferredItemEncoding: .current)
            .onChange(of: pickerItems) { _, newValue in
                guard !newValue.isEmpty else { return }
                let picked = newValue
                pickerItems = []
                Task { await store.importPhotos(picked) }
            }
            .fullScreenCover(item: $viewerItem) { item in
                FullResViewer(items: filtered, startID: item.id)
                    .navigationTransition(.zoom(sourceID: item.id, in: ns))
                    .environment(store)
                    .environment(motion)
            }
            .confirmationDialog("Remove \(selection.count) photos from Spin?",
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    store.delete(Set(selection))
                    selection.removeAll()
                    selecting = false
                }
            } message: {
                Text("They stay in your iPhone's Photos library.")
            }
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    chip("All", "square.stack", nil, .white)
                    ForEach(Mood.allCases) { mood in
                        chip(mood.title, mood.symbol, mood, mood.tint)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        }
    }

    private func chip(_ title: String, _ symbol: String, _ mood: Mood?, _ tint: Color) -> some View {
        let active = filter == mood
        return Button {
            withAnimation(.smooth) { filter = mood }
        } label: {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(active ? Glass.regular.tint(tint.opacity(0.45)).interactive() : Glass.regular.interactive(), in: .capsule)
    }

    private var selectionBar: some View {
        GlassEffectContainer(spacing: 16) {
            HStack(spacing: 12) {
                Button { confirmDelete = true } label: {
                    Image(systemName: "trash").frame(width: 22, height: 22)
                }
                .buttonStyle(.glass)
                .disabled(selection.isEmpty)

                Text(selection.isEmpty ? "Tap photos in the order to view" : "\(selection.count) selected")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(maxWidth: .infinity)

                Button {
                    let items = selectedItems
                    guard !items.isEmpty else { return }
                    onViewSet(items)
                } label: {
                    Label("View \(selection.count)", systemImage: "play.fill")
                        .font(.headline)
                }
                .buttonStyle(.glassProminent)
                .disabled(selection.isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private func toggle(_ item: PhotoItem) {
        withAnimation(.snappy) {
            if let i = selection.firstIndex(of: item.id) {
                selection.remove(at: i)
            } else {
                selection.append(item.id)
            }
        }
    }
}

private struct GridCell: View {
    @Environment(PhotoStore.self) private var store
    let item: PhotoItem
    let order: Int?
    let selecting: Bool
    @State private var image: UIImage?

    var body: some View {
        Color(white: 0.12)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let shown = store.cachedThumbnail(for: item) ?? image {
                    Image(uiImage: shown)
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipped()
            .overlay {
                if order != nil { Color.black.opacity(0.28) }
            }
            .overlay(alignment: .topTrailing) {
                if selecting { badge.padding(6) }
            }
            .contentShape(Rectangle())
            .task(id: item.id) { image = await store.thumbnail(for: item) }
    }

    private var badge: some View {
        ZStack {
            Circle().fill(order != nil ? Color.accentColor : Color.black.opacity(0.25))
            Circle().strokeBorder(.white, lineWidth: 1.5)
            if let order {
                Text("\(order)").font(.caption.bold()).foregroundStyle(.black)
            }
        }
        .frame(width: 24, height: 24)
    }
}
