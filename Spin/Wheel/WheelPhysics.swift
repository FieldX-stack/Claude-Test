import SwiftUI
import QuartzCore
import Observation

/// Drives the wheel at display refresh rate (up to 120 Hz on ProMotion):
/// finger drag, momentum flick with friction, spring snap to the nearest
/// photo, and a slow idle drift so the wheel keeps turning on its own.
@MainActor
@Observable
final class WheelPhysics {
    private(set) var position: Double = 0
    private(set) var centeredIndex: Int = 0
    private(set) var isDragging = false
    private(set) var count: Int = 0
    var autoSpin = true

    @ObservationIgnored private var velocity: Double = 0
    @ObservationIgnored private var dragStart: Double = 0
    @ObservationIgnored private var target: Double?
    @ObservationIgnored private var lastInteraction: CFTimeInterval = CACurrentMediaTime()
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var lastTimestamp: CFTimeInterval = 0
    private let haptics = UISelectionFeedbackGenerator()

    private let driftSpeed = 0.18          // photos per second when idle
    private let idleBeforeDrift: CFTimeInterval = 3.5

    // MARK: Public API

    func setCount(_ n: Int) {
        count = n
        guard n > 0 else {
            position = 0
            centeredIndex = 0
            return
        }
        normalize()
        updateCentered(haptic: false)
    }

    /// Signed distance of a photo from the centre, wrapped around the ring.
    func rel(of index: Int) -> Double {
        guard count > 0 else { return 0 }
        let n = Double(count)
        var r = Double(index) - position
        r -= (r / n).rounded() * n
        return r
    }

    func start() {
        guard link == nil else { return }
        let proxy = DisplayLinkProxy { [weak self] link in
            MainActor.assumeIsolated { self?.tick(link) }
        }
        let l = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.fire(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
        haptics.prepare()
    }

    func stop() {
        link?.invalidate()
        link = nil
        lastTimestamp = 0
    }

    func beginDrag() {
        isDragging = true
        dragStart = position
        velocity = 0
        target = nil
        touch()
        haptics.prepare()
    }

    func updateDrag(translation: CGFloat, spacing: CGFloat) {
        guard isDragging, spacing > 0 else { return }
        position = dragStart - Double(translation / spacing)
        updateCentered(haptic: true)
        touch()
    }

    func endDrag(velocity v: CGFloat, spacing: CGFloat) {
        isDragging = false
        guard spacing > 0 else { return }
        velocity = max(-35, min(35, -Double(v / spacing)))
        touch()
    }

    func focus(on index: Int) {
        guard count > 0 else { return }
        target = position + rel(of: index)
        velocity = 0
        touch()
    }

    // MARK: Simulation

    private func touch() { lastInteraction = CACurrentMediaTime() }

    private func normalize() {
        guard count > 0, target == nil, !isDragging else { return }
        let n = Double(count)
        if position < 0 || position >= n {
            position -= (position / n).rounded(.down) * n
        }
    }

    private func updateCentered(haptic: Bool) {
        guard count > 0 else { return }
        let c = ((Int(position.rounded()) % count) + count) % count
        if c != centeredIndex {
            centeredIndex = c
            if haptic { haptics.selectionChanged() }
        }
    }

    private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let dt = lastTimestamp == 0 ? 1.0 / 60.0 : min(max(now - lastTimestamp, 1.0 / 240.0), 1.0 / 20.0)
        lastTimestamp = now
        guard count > 0, !isDragging else { return }

        var p = position
        var v = velocity
        let userDriven = CACurrentMediaTime() - lastInteraction < idleBeforeDrift

        if let t = target {
            (p, v) = spring(p, v, to: t, dt: dt, stiffness: 80)
            if abs(t - p) < 0.0005 && abs(v) < 0.01 {
                p = t; v = 0; target = nil
            }
        } else if abs(v) > 0.6 && userDriven {
            // Free spin after a flick
            p += v * dt
            v *= exp(-2.2 * dt)
        } else if autoSpin && !userDriven {
            // Gentle idle drift
            v += (driftSpeed - v) * min(1, dt * 0.9)
            p += v * dt
        } else {
            // Settle on the nearest photo
            let t = p.rounded()
            if abs(t - p) < 0.0005 && abs(v) < 0.01 {
                p = t; v = 0
            } else {
                (p, v) = spring(p, v, to: t, dt: dt, stiffness: 110)
            }
        }

        velocity = v
        if abs(p - position) > 1e-6 {
            position = p
            normalize()
            updateCentered(haptic: userDriven)
        }
    }

    /// Critically damped spring, sub-stepped for stability.
    private func spring(_ p: Double, _ v: Double, to t: Double, dt: Double, stiffness k: Double) -> (Double, Double) {
        let c = 2 * k.squareRoot()
        var p = p, v = v
        let steps = 4
        let h = dt / Double(steps)
        for _ in 0..<steps {
            let a = k * (t - p) - c * v
            v += a * h
            p += v * h
        }
        return (p, v)
    }
}

private final class DisplayLinkProxy: NSObject {
    let handler: (CADisplayLink) -> Void
    init(_ handler: @escaping (CADisplayLink) -> Void) { self.handler = handler }
    @objc func fire(_ link: CADisplayLink) { handler(link) }
}
