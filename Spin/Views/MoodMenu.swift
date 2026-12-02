import SwiftUI

/// Left-hand panel: pick a mood (or any) to get a random set of N photos.
struct MoodMenu: View {
    @Environment(PhotoStore.self) private var store
    @Binding var setSize: Int
    @Binding var autoSpin: Bool
    var onPick: (Mood?) -> Void
    var onAdd: () -> Void
    var onClose: () -> Void

    private var maxSize: Int { max(2, min(12, store.items.count)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow { tile(.cozy); tile(.moody) }
                GridRow { tile(.bright); tile(.intense) }
            }

            Button { onPick(nil) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "shuffle")
                    Text("Any mood")
                    Spacer()
                    Text("\(store.items.count)")
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.6))
                }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .frame(height: 42)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.1)))
                .contentShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(PressScaleStyle())
            .disabled(store.items.isEmpty)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("\(min(setSize, maxSize)) \(setSize == 1 ? "photo" : "photos")")
                    Spacer()
                    Text("per set").foregroundStyle(.white.opacity(0.5))
                }
                .font(.footnote.weight(.semibold))
                Slider(
                    value: Binding(
                        get: { Double(min(setSize, maxSize)) },
                        set: { setSize = Int($0.rounded()) }
                    ),
                    in: 1...Double(maxSize),
                    step: 1
                )
            }
            .padding(.horizontal, 4)

            HStack(spacing: 8) {
                pill("Add", "plus", action: onAdd)
                pill(autoSpin ? "Spinning" : "Still", autoSpin ? "rotate.3d" : "pause") { autoSpin.toggle() }
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.bold))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(width: 290)
        .foregroundStyle(.white)
    }

    private func tile(_ mood: Mood) -> some View {
        let n = store.items(for: mood).count
        return Button { onPick(mood) } label: {
            VStack(alignment: .leading) {
                Image(systemName: mood.symbol)
                    .font(.system(size: 17, weight: .semibold))
                Spacer(minLength: 0)
                HStack {
                    Text(mood.title).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(n)").font(.caption.weight(.semibold)).monospacedDigit().opacity(0.7)
                }
            }
            .padding(12)
            .frame(width: 126, height: 70, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(LinearGradient(colors: [mood.tint.opacity(0.45), mood.tint.opacity(0.12)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(PressScaleStyle())
        .disabled(n == 0)
        .opacity(n == 0 ? 0.4 : 1)
    }

    private func pill(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(Capsule().fill(.white.opacity(0.1)))
        }
        .buttonStyle(.plain)
    }
}
