import AppKit
import VNPCore

/// Moves the menu bar logo towards its new state like a soft spring. It only runs while something moves.
@MainActor final class LogoMotion: ObservableObject {
    @Published private(set) var position = Logo.off
    private var target = Logo.off
    private var speed: CGFloat = 0
    private var timer: Timer?
    private var last = 0.0
    private var budget = MotionBudget()
    private var waiting: Task<Void, Never>?

    func move(to target: CGFloat) {
        guard target != self.target else { return }
        self.target = target
        waiting?.cancel()
        waiting = nil
        if !budget.mayMove(at: CACurrentMediaTime()) {
            jump()
        } else if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            stop()
        } else if timer == nil, position != target {
            last = CACurrentMediaTime()
            let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.step(to: CACurrentMediaTime()) }
            }
            // Keeps moving while a menu is open.
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }
    }

    /// Shows the newest state without movement, now or as soon as it may.
    private func jump() {
        let wait = budget.waitToJump(at: CACurrentMediaTime())
        guard wait > 0 else { return stop() }
        waiting = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            if !Task.isCancelled { self?.jump() }
        }
    }

    private func step(to now: Double) {
        (position, speed) = Self.spring(position, speed, target, elapsed: min(now - last, 0.05))
        last = now
        if abs(target - position) < 0.002, abs(speed) < 0.02 { stop() }
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        speed = 0
        position = target
    }

    /// A critically damped spring: no overshoot, and a change of direction halfway stays smooth. Settles in about 0.7 s.
    nonisolated static func spring(_ position: CGFloat, _ speed: CGFloat, _ target: CGFloat, elapsed: Double) -> (CGFloat, CGFloat) {
        let stiffness: CGFloat = 11
        let distance = position - target
        let push = speed + stiffness * distance
        let decay = exp(-stiffness * elapsed)
        return (target + (distance + push * elapsed) * decay, (speed - stiffness * push * elapsed) * decay)
    }
}
