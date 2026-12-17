import Foundation

/// Totals over all peers, from WireGuard's runtime status text. Keys in that text are ignored.
public struct TunnelStatistics: Codable, Equatable, Sendable {
    public var received: UInt64 = 0
    public var sent: UInt64 = 0
    public var lastHandshake: Date?

    public init(runtime: String) {
        for line in runtime.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1)
            guard parts.count == 2, let value = UInt64(parts[1]) else { continue }
            switch parts[0] {
            case "rx_bytes": received += value
            case "tx_bytes": sent += value
            case "last_handshake_time_sec" where value > 0:
                lastHandshake = max(lastHandshake ?? .distantPast, Date(timeIntervalSince1970: TimeInterval(value)))
            default: break
            }
        }
    }
}
