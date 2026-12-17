import Foundation

public struct Traffic: Equatable, Sendable {
    public var received: UInt64
    public var sent: UInt64
}

/// Everything here works without root. Handshake time does not (`wg show` needs root),
/// so "is the server answering" is judged by received bytes.
public enum NetworkStatus {
    /// The utun interface this tunnel runs on, if it is up. The .name file separates our
    /// tunnels from other VPN apps that may use the same config and address.
    public static func activeInterface(for tunnel: Tunnel, runFolder: String = "/var/run/wireguard") -> String? {
        guard FileManager.default.fileExists(atPath: "\(runFolder)/\(tunnel.name).name") else { return nil }
        return interface(withAnyOf: tunnel.config.addresses)
    }

    /// The interface of another app (say, the official WireGuard) already using this profile's address.
    public static func conflictingInterface(for tunnel: Tunnel, runFolder: String = "/var/run/wireguard") -> String? {
        guard activeInterface(for: tunnel, runFolder: runFolder) == nil else { return nil }
        return interface(withAnyOf: tunnel.config.addresses)
    }

    static func interface(withAnyOf addresses: [String], prefix: String = "utun") -> String? {
        let wanted = Set(addresses.compactMap(canonical))
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0 else { return nil }
        defer { freeifaddrs(head) }
        var next = head
        while let item = next?.pointee {
            next = item.ifa_next
            guard let address = item.ifa_addr else { continue }
            let name = String(cString: item.ifa_name)
            guard name.hasPrefix(prefix) else { continue }
            let bytes: [UInt8]
            switch Int32(address.pointee.sa_family) {
            case AF_INET:
                bytes = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
                    withUnsafeBytes(of: $0.pointee.sin_addr) { Array($0) }
                }
            case AF_INET6:
                bytes = address.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) {
                    withUnsafeBytes(of: $0.pointee.sin6_addr) { Array($0) }
                }
            default: continue
            }
            if wanted.contains(bytes) { return name }
        }
        return nil
    }

    private static func canonical(_ address: String) -> [UInt8]? {
        var v4 = in_addr()
        if inet_pton(AF_INET, address, &v4) == 1 { return withUnsafeBytes(of: v4) { Array($0) } }
        var v6 = in6_addr()
        if inet_pton(AF_INET6, address, &v6) == 1 { return withUnsafeBytes(of: v6) { Array($0) } }
        return nil
    }

    /// 64-bit counters from the routing sysctl (getifaddrs wraps at 4 GB).
    public static func traffic(on interface: String) -> Traffic? {
        let index = if_nametoindex(interface)
        guard index != 0 else { return nil }
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, Int32(index)]
        var size = 0
        guard sysctl(&mib, 6, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 6, &buffer, &size, nil, 0) == 0 else { return nil }

        return buffer.withUnsafeBytes { raw in
            var offset = 0
            while offset + 4 <= size {
                let length = Int(raw.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
                guard length > 0 else { return nil }
                if raw[offset + 3] == UInt8(RTM_IFINFO2), offset + MemoryLayout<if_msghdr2>.size <= size {
                    let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    if UInt32(header.ifm_index) == index {
                        return Traffic(received: header.ifm_data.ifi_ibytes, sent: header.ifm_data.ifi_obytes)
                    }
                }
                offset += length
            }
            return nil
        }
    }

    /// The interface internet traffic currently leaves through.
    public static func internetInterface() async -> String? {
        guard let result = try? await Shell.run("/sbin/route", ["-n", "get", "1.1.1.1"]) else { return nil }
        return result.output.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { $0.hasPrefix("interface:") }
            .map { $0.dropFirst("interface:".count).trimmingCharacters(in: .whitespaces) }
    }
}
