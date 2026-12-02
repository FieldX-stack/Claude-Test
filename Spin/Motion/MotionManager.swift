import CoreMotion
import UIKit
import Observation

/// Turns device tilt into a smooth -1...1 value in screen space (x right, y down).
/// The "rest" angle slowly follows how you hold the phone, so the effect
/// re-centres itself whether you're lying down or sitting up.
@MainActor
@Observable
final class MotionManager {
    private(set) var tilt: CGSize = .zero
    /// 0 when Reduce Motion is on.
    var intensity: Double = 1

    private let manager = CMMotionManager()
    @ObservationIgnored private var baseX = 0.0
    @ObservationIgnored private var baseY = 0.0
    @ObservationIgnored private var hasBase = false
    @ObservationIgnored private var smoothX = 0.0
    @ObservationIgnored private var smoothY = 0.0
    @ObservationIgnored private var orientation: UIInterfaceOrientation = .portrait
    @ObservationIgnored private var frameCount = 0

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        hasBase = false
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let g = motion.gravity
            MainActor.assumeIsolated {
                self?.process(gx: g.x, gy: g.y)
            }
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
        hasBase = false
    }

    private func process(gx: Double, gy: Double) {
        frameCount += 1
        if frameCount % 30 == 1 { orientation = Self.interfaceOrientation() }

        if !hasBase {
            baseX = gx; baseY = gy; hasBase = true
        }
        baseX += (gx - baseX) * 0.006
        baseY += (gy - baseY) * 0.006
        let dx = gx - baseX
        let dy = gy - baseY

        // Map device axes to screen axes for the current interface orientation.
        let sx: Double, sy: Double
        switch orientation {
        case .landscapeRight: sx = -dy; sy = -dx
        case .landscapeLeft: sx = dy; sy = dx
        case .portraitUpsideDown: sx = -dx; sy = dy
        default: sx = dx; sy = -dy
        }

        let range = 0.32
        let tx = max(-1, min(1, sx / range))
        let ty = max(-1, min(1, sy / range))
        smoothX += (tx - smoothX) * 0.2
        smoothY += (ty - smoothY) * 0.2

        let nx = smoothX * intensity
        let ny = smoothY * intensity
        if abs(nx - tilt.width) > 0.002 || abs(ny - tilt.height) > 0.002 {
            tilt = CGSize(width: nx, height: ny)
        }
    }

    private static func interfaceOrientation() -> UIInterfaceOrientation {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        return scene?.effectiveGeometry.interfaceOrientation ?? .portrait
    }
}
