import Foundation

/// Which network interface belongs to which connection.
///
/// macOS does not tell. While one server replaces another, the interfaces of both are open in the
/// same process, and taking the old one leaves a VPN that is connected but carries nothing.
public final class InterfaceClaims: @unchecked Sendable {
    public struct Interface: Hashable, Sendable {
        public let descriptor: Int32
        public let name: String
        public init(descriptor: Int32, name: String) { self.descriptor = descriptor; self.name = name }
    }

    private let lock = NSLock()
    /// False once the connection has ended: macOS closes its interface a little later, and may then
    /// give the same number and name to a new one.
    private var inUse: [Interface: Bool] = [:]

    public init() {}

    /// Picks the interface nobody has had yet, or else one whose connection has ended.
    public func claim(from open: [Interface]) -> Interface? {
        lock.withLock {
            inUse = inUse.filter { open.contains($0.key) }
            let mine = open.first { inUse[$0] == nil } ?? open.first { inUse[$0] == false }
            if let mine { inUse[mine] = true }
            return mine
        }
    }

    public func release(_ interface: Interface) {
        lock.withLock { if inUse[interface] != nil { inUse[interface] = false } }
    }
}
