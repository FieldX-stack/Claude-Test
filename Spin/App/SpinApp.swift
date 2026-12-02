import SwiftUI

@main
struct SpinApp: App {
    @State private var store = PhotoStore()
    @State private var motion = MotionManager()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(motion)
                .preferredColorScheme(.dark)
                .tint(Color(red: 1.0, green: 0.72, blue: 0.45))
        }
    }
}
