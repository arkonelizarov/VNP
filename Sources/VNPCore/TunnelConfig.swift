import Foundation

public enum ConfigError: LocalizedError, Equatable {
    case amnezia
    case binary
    case unknownKey(String, line: Int)
    case badValue(String, line: Int)
    case badLine(Int)
    case missing(String)

    public var errorDescription: String? {
        switch self {
        case .amnezia: "This is an AmneziaWG config. Standard WireGuard does not support it."
        case .binary: "This does not look like a WireGuard text config."
        case .unknownKey(let key, let line): "Line \(line): unknown setting “\(key)”."
        case .badValue(let key, let line): "Line \(line): invalid value for “\(key)”."
        case .badLine(let line): "Line \(line): could not be read."
        case .missing(let what): "The config is missing “\(what)”."
        }
    }
}

/// A validated WireGuard config.
///
/// An imported file is never used as is: only known keys with checked values are kept, and
/// `rendered` is rebuilt from them. Scripts such as PostUp are dropped; VNP never runs them.
public struct TunnelConfig: Equatable, Sendable {
    typealias Entry = (key: String, value: String)

    private(set) var interface: [Entry] = []
    private(set) var peers: [[Entry]] = []
    /// True when the source had PreUp/PostUp/PreDown/PostDown scripts, which are dropped.
    public private(set) var hadScripts = false

    public static func == (a: Self, b: Self) -> Bool { a.rendered == b.rendered }

    private static let interfaceKeys = ["PrivateKey", "ListenPort", "FwMark", "Address", "DNS", "MTU", "Table"]
    private static let peerKeys = ["PublicKey", "PresharedKey", "AllowedIPs", "Endpoint", "PersistentKeepalive"]
    private static let scriptKeys = ["preup", "postup", "predown", "postdown"]
    private static let amneziaKeys: Set<String> = [
        "jc", "jmin", "jmax", "s1", "s2", "s3", "s4", "h1", "h2", "h3", "h4",
        "i1", "i2", "i3", "i4", "i5", "j1", "j2", "j3", "itime",
    ]

    public init(parsing source: String) throws {
        let text = source
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        guard !text.unicodeScalars.contains(where: { $0.value < 32 && $0 != "\n" && $0 != "\t" }) else {
            throw ConfigError.binary
        }

        enum Section { case none, interface, peer }
        var section = Section.none

        for (index, raw) in text.components(separatedBy: "\n").enumerated() {
            let number = index + 1
            let line = raw.prefix { $0 != "#" }.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }

            if line.hasPrefix("[") {
                switch line.lowercased() {
                case "[interface]": section = .interface
                case "[peer]": section = .peer; peers.append([])
                default: throw ConfigError.badLine(number)
                }
                continue
            }

            guard let equals = line.firstIndex(of: "=") else { throw ConfigError.badLine(number) }
            let key = line[..<equals].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
            let lower = key.lowercased()

            if lower == "saveconfig" { continue }
            if Self.scriptKeys.contains(lower) { hadScripts = true; continue }

            let allowed: [String]
            switch section {
            case .none: throw ConfigError.badLine(number)
            case .interface: allowed = Self.interfaceKeys
            case .peer: allowed = Self.peerKeys
            }
            guard let name = allowed.first(where: { $0.lowercased() == lower }) else {
                if Self.amneziaKeys.contains(lower) { throw ConfigError.amnezia }
                throw ConfigError.unknownKey(key, line: number)
            }
            // Some generators leave optional keys blank.
            if value.isEmpty, ["DNS", "PresharedKey", "MTU", "AllowedIPs"].contains(name) { continue }
            guard Self.isValid(value, for: name) else { throw ConfigError.badValue(name, line: number) }

            if section == .interface {
                interface.append((name, value))
            } else {
                peers[peers.count - 1].append((name, value))
            }
        }

        for key in ["PrivateKey", "Address"] where !interface.contains(where: { $0.key == key }) {
            throw ConfigError.missing(key)
        }
        guard !peers.isEmpty else { throw ConfigError.missing("[Peer]") }
        for key in ["PublicKey", "Endpoint"] where !peers.allSatisfy({ $0.contains { $0.key == key } }) {
            throw ConfigError.missing(key)
        }
    }

    public var rendered: String { render(interface) }

    /// WireGuardKit rejects the keys that only make sense to wg-quick.
    public var renderedForWireGuardKit: String { render(interface.filter { !["Table", "FwMark"].contains($0.key) }) }

    private func render(_ interface: [Entry]) -> String {
        func block(_ title: String, _ entries: [Entry]) -> String {
            "[\(title)]\n" + entries.map { "\($0.key) = \($0.value)\n" }.joined()
        }
        return ([block("Interface", interface)] + peers.map { block("Peer", $0) }).joined(separator: "\n")
    }

    public var endpoint: String? {
        peers.first?.first { $0.key == "Endpoint" }?.value
    }

    /// The servers given by name: their addresses must be looked up before connecting.
    public var hosts: [String] {
        var seen = Set<String>()
        return peers.joined().filter { $0.key == "Endpoint" }.compactMap { Self.host($0.value) }
            .filter { !Self.isIP($0) && seen.insert($0).inserted }
    }

    /// The same config with known addresses in place of names.
    public func reaching(_ addresses: [String: String]) -> TunnelConfig {
        var copy = self
        copy.peers = peers.map { $0.map { entry in
            guard entry.key == "Endpoint", let host = Self.host(entry.value), let address = addresses[host], Self.isIP(address) else { return entry }
            return (entry.key, (Self.isIPv6(address) ? "[\(address)]" : address) + entry.value.dropFirst(host.count))
        } }
        return copy
    }

    /// Nil for an IPv6 address in brackets, which needs no lookup.
    private static func host(_ endpoint: String) -> String? {
        endpoint.hasPrefix("[") ? nil : endpoint.lastIndex(of: ":").map { String(endpoint[..<$0]) }
    }

    /// True when the server carries all internet traffic, not just some addresses. Written as one
    /// route or as its two halves. Only IPv4 counts: closing everything else off for a server
    /// that carries just IPv6 would cut the Mac off from most of the internet.
    public var routesAllTraffic: Bool {
        let routes = Set(peers.joined().filter { $0.key == "AllowedIPs" }.flatMap { Self.list($0.value) }.compactMap(Self.ipv4Route))
        return routes.contains("0/0") || routes.isSuperset(of: ["0/1", "128/1"])
    }

    /// "0/0", "0/1" or "128/1" for the routes that matter here, however their address is written.
    private static func ipv4Route(_ value: String) -> String? {
        let parts = value.split(separator: "/")
        guard parts.count == 2, isIPv4(String(parts[0])), let prefix = Int(parts[1]), prefix <= 1,
              let first = parts[0].split(separator: ".").first.flatMap({ Int($0) }) else { return nil }
        return "\(prefix == 1 && first >= 128 ? 128 : 0)/\(prefix)"
    }

    // MARK: - Validation

    private static func list(_ value: String) -> [String] {
        value.split(whereSeparator: { $0 == "," || $0 == " " || $0 == "\t" }).map(String.init)
    }

    private static func isValid(_ value: String, for key: String) -> Bool {
        switch key {
        case "PrivateKey", "PublicKey", "PresharedKey":
            return value.utf8.count == 44 && Data(base64Encoded: value)?.count == 32
        case "Address", "AllowedIPs":
            let items = list(value)
            return !items.isEmpty && items.allSatisfy(isCIDR)
        case "DNS":
            let items = list(value)
            return !items.isEmpty && items.allSatisfy { isIP($0) || isHost($0) }
        case "MTU": return number(value, in: 576...65535)
        case "ListenPort": return number(value, in: 0...65535)
        case "PersistentKeepalive": return value == "off" || number(value, in: 0...65535)
        case "FwMark": return value == "off" || value.wholeMatch(of: /0x[0-9a-fA-F]{1,8}|[0-9]{1,10}/) != nil
        case "Table": return ["auto", "main", "off"].contains(value)
        case "Endpoint":
            guard let colon = value.lastIndex(of: ":"),
                  number(String(value[value.index(after: colon)...]), in: 1...65535) else { return false }
            let host = String(value[..<colon])
            if host.hasPrefix("["), host.hasSuffix("]") { return isIPv6(String(host.dropFirst().dropLast())) }
            return isHost(host)
        default: return false
        }
    }

    private static func number(_ value: String, in range: ClosedRange<Int>) -> Bool {
        value.wholeMatch(of: /[0-9]{1,6}/) != nil && Int(value).map(range.contains) == true
    }

    private static func isHost(_ value: String) -> Bool {
        value.utf8.count <= 253 && value.wholeMatch(of: /[A-Za-z0-9_]([A-Za-z0-9._\-]*[A-Za-z0-9_.])?/) != nil
    }

    private static func isIPv4(_ value: String) -> Bool { var a = in_addr(); return inet_pton(AF_INET, value, &a) == 1 }
    private static func isIPv6(_ value: String) -> Bool { var a = in6_addr(); return inet_pton(AF_INET6, value, &a) == 1 }
    static func isIP(_ value: String) -> Bool { isIPv4(value) || isIPv6(value) }

    private static func isCIDR(_ value: String) -> Bool {
        let parts = value.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard let ip = parts.first, parts.count <= 2, isIP(ip) else { return false }
        return parts.count == 1 || number(parts[1], in: 0...(isIPv4(ip) ? 32 : 128))
    }
}
