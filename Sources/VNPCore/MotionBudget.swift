import Foundation

/// Lets an icon move softly, but not without end: while a VPN keeps failing, its state may change several times
/// a second, and drawing the icon all that time would keep the processor busy.
public struct MotionBudget {
    /// Turning a server on and off again takes three or four.
    static let moves = 12
    static let period: TimeInterval = 60
    /// Without movement the icon changes at most this often.
    static let pause: TimeInterval = 1

    private var moved: [TimeInterval] = []
    private var jumped = -TimeInterval.infinity

    public init() {}

    /// Says whether one more movement may start now, and counts it.
    public mutating func mayMove(at now: TimeInterval) -> Bool {
        moved.removeAll { now - $0 >= Self.period }
        guard moved.count < Self.moves else { return false }
        moved.append(now)
        return true
    }

    /// How long a change without movement has to wait. Zero means now, and counts it.
    public mutating func waitToJump(at now: TimeInterval) -> TimeInterval {
        let wait = jumped + Self.pause - now
        guard wait <= 0 else { return wait }
        jumped = now
        return 0
    }
}
