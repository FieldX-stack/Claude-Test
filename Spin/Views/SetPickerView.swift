import SwiftUI

/// Shows the randomly chosen set with a "Change" button under each photo,
/// then "View the set" moves on to the spin view.
struct SetPickerView: View {
    @Environment(PhotoStore.self) private var store
    @Environment(MotionManager.self) private var motion
    @Binding var proposal: SetProposal
    var onClose: () -> Void
    var onPlay: () -> Void

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            let side = min(landscape ? geo.size.height * 0.4 : geo.size.width * 0.5, 230)

            VStack(spacing: landscape ? 12 : 24) {
                Text(proposal.mood.map { "\($0.title) set" } ?? "Random set")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.8))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 22) {
                        ForEach(Array(proposal.items.enumerated()), id: \.element.id) { index, item in
                            pickCard(item, index: index, side: side)
                                .transition(.asymmetric(insertion: .scale(scale: 0.85).combined(with: .opacity),
                                                        removal: .opacity))
                        }
                    }
                    .padding(.horizontal, 40)
                    .padding(.vertical, 12)
                    .frame(minWidth: geo.size.width)
                }
                .scrollClipDisabled()

                Button(action: onPlay) {
                    Label("View the set", systemImage: "play.fill")
                        .font(.headline)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.glassProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color.black.opacity(0.88).ignoresSafeArea())
        .overlay(alignment: .topLeading) {
            GlassCircleButton(systemName: "xmark", action: onClose)
                .padding(.leading, 20)
                .padding(.top, 10)
        }
    }

    private var canChange: Bool {
        store.items(for: proposal.mood).count > proposal.items.count
    }

    private func pickCard(_ item: PhotoItem, index: Int, side: CGFloat) -> some View {
        let tilt = motion.tilt
        return VStack(spacing: 4) {
            ThumbCover(item: item, size: CGSize(width: side, height: side), tilt: tilt,
                       shine: 0.5 + Double(tilt.width) * 0.8, glare: 0.8, cornerRadius: 4, shadow: true)
                .rotation3DEffect(.degrees(Double(tilt.width) * 8), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                .rotation3DEffect(.degrees(Double(-tilt.height) * 8), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
                .padding(.bottom, 6)
            Text(item.shortDate)
                .font(.footnote.weight(.semibold))
            Text(item.mood.title)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.55))
            Button { change(index) } label: {
                Label("Change", systemImage: "arrow.triangle.2.circlepath")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(.glass)
            .controlSize(.small)
            .disabled(!canChange)
            .padding(.top, 2)
        }
    }

    private func change(_ index: Int) {
        let used = Set(proposal.items.map(\.id))
        guard let replacement = store.items(for: proposal.mood)
            .filter({ !used.contains($0.id) })
            .randomElement() else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
            proposal.items[index] = replacement
        }
    }
}
