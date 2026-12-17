import Foundation
import Testing
@testable import VNPCore

private let key = Data(repeating: 7, count: 32).base64EncodedString()

private func conf(interface: String = "", peer: String = "", endpoint: String = "vpn.example.com:51820") -> String {
    """
    [Interface]
    PrivateKey = \(key)
    Address = 10.0.0.2/32, fd00::2/128
    DNS = 1.1.1.1
    \(interface)

    [Peer]
    PublicKey = \(key) # comment
    AllowedIPs = 0.0.0.0/0, ::/0
    Endpoint = \(endpoint)
    \(peer)
    """
}

private func temporaryFolder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appending(path: "vnp-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@Suite struct ConfigTests {
    @Test func parsesAndRoundTrips() throws {
        let config = try TunnelConfig(parsing: conf().replacingOccurrences(of: "\n", with: "\r\n"))
        #expect(config.addresses == ["10.0.0.2", "fd00::2"])
        #expect(config.endpoint == "vpn.example.com:51820")
        #expect(try TunnelConfig(parsing: config.rendered) == config)
        #expect(!config.rendered.contains("\r"))
    }

    @Test(arguments: ["PostUp", "postup", "  PREUP ", "PostDown\t", "PreDown"])
    func scriptsNeverSurvive(_ hook: String) throws {
        for text in [conf(interface: "\(hook)=touch /tmp/pwned"), conf(peer: "\(hook) = touch /tmp/pwned")] {
            let config = try TunnelConfig(parsing: text)
            #expect(config.hadScripts)
            #expect(!config.rendered.contains("pwned"))
        }
    }

    @Test func rejectsSmuggledScripts() {
        #expect(throws: ConfigError.binary) { try TunnelConfig(parsing: conf(interface: "Post\0Up = id")) }
        #expect(throws: ConfigError.self) { try TunnelConfig(parsing: conf(interface: "DNS = 1.1.1.1\u{2028}PostUp = id")) }
        #expect(throws: ConfigError.self) { try TunnelConfig(parsing: conf(interface: "MTU = $(id)")) }
    }

    @Test func explainsProblems() {
        #expect(throws: ConfigError.amnezia) { try TunnelConfig(parsing: conf(interface: "Jc = 4")) }
        #expect(throws: ConfigError.missing("PrivateKey")) { try TunnelConfig(parsing: "[Interface]\nAddress = 10.0.0.2") }
        #expect(throws: ConfigError.self) { try TunnelConfig(parsing: conf(endpoint: "vpn.example.com")) }
    }

    @Test func acceptsIPv6Endpoint() throws {
        #expect(try TunnelConfig(parsing: conf(endpoint: "[2001:db8::1]:51820")).endpoint == "[2001:db8::1]:51820")
    }
}

@Suite struct StoreTests {
    @Test func savesPrivatelyWithUniqueValidNames() throws {
        let root = try temporaryFolder()
        let store = TunnelStore(folder: root.appending(path: "T"))
        let config = try TunnelConfig(parsing: conf())
        let first = try store.add(config, suggestedName: "Мой сервер Германия")
        let second = try store.add(config, suggestedName: "Мой сервер Германия")
        for tunnel in [first, second] {
            #expect(tunnel.name.wholeMatch(of: /[a-zA-Z0-9_=+.\-]{1,15}/) != nil)
            let mode = try FileManager.default.attributesOfItem(atPath: tunnel.url.path)[.posixPermissions] as? Int
            #expect(mode == 0o600)
        }
        #expect(first.name != second.name)
        #expect(store.load().count == 2)
    }
}

/// Pretends to be networksetup.
private final class FakeNetwork {
    var dns: [String: [String]]
    init(_ dns: [String: [String]]) { self.dns = dns }

    func run(_ a: [String]) -> String {
        switch a[0] {
        case "-listallnetworkservices": return "An asterisk (*) denotes...\n" + dns.keys.sorted().joined(separator: "\n")
        case "-getdnsservers": return dns[a[1]]!.isEmpty ? "There aren't any DNS Servers set on \(a[1])." : dns[a[1]]!.joined(separator: "\n")
        case "-setdnsservers": dns[a[1]] = a[2] == "Empty" ? [] : Array(a.dropFirst(2)); return ""
        case "-getsearchdomains": return "There aren't any Search Domains set on \(a[1])."
        default: return ""
        }
    }
}

@Suite struct DNSTests {
    let vpn = ["10.0.0.1"]

    @Test func restoresOriginalsEvenAfterCrash() throws {
        let original = ["Wi-Fi": [], "USB LAN": ["8.8.8.8", "1.1.1.1"]]
        let network = FakeNetwork(original)
        let file = try temporaryFolder().appending(path: "dns.json")
        func dns() -> SystemDNS { SystemDNS(file: file, networksetup: network.run) }

        try dns().apply(servers: vpn, search: [])
        #expect(network.dns == ["Wi-Fi": vpn, "USB LAN": vpn])
        // Applied again without a restore: the VPN's DNS must not become "the original".
        try dns().apply(servers: vpn, search: [])
        dns().restore(vpnServers: vpn)
        #expect(network.dns == original)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func healsLeftoverVPNServers() throws {
        let network = FakeNetwork(["Wi-Fi": vpn, "USB LAN": ["8.8.8.8"]])
        SystemDNS(file: try temporaryFolder().appending(path: "none"), networksetup: network.run).restore(vpnServers: vpn)
        #expect(network.dns == ["Wi-Fi": [], "USB LAN": ["8.8.8.8"]])
    }

    @Test func splitsServersAndSearchDomains() throws {
        let config = try TunnelConfig(parsing: conf(interface: "DNS = fd00::1, corp.example"))
        #expect(config.dnsServers == ["1.1.1.1", "fd00::1"])
        #expect(config.searchDomains == ["corp.example"])
        #expect(!config.renderedWithoutDNS.contains("DNS"))
        #expect(config.renderedWithoutDNS.contains("PrivateKey"))
    }
}

@Suite struct SystemTunnelTests {
    @Test func sumsPeersAndFindsLatestHandshake() {
        let stats = TunnelStatistics(runtime: "private_key=00\nrx_bytes=5\ntx_bytes=1\nlast_handshake_time_sec=100\npublic_key=aa\nrx_bytes=7\ntx_bytes=2\nlast_handshake_time_sec=0\n")
        #expect(stats.received == 12)
        #expect(stats.sent == 3)
        #expect(stats.lastHandshake == Date(timeIntervalSince1970: 100))
    }

    @Test func dropsWgQuickOnlyKeys() throws {
        let text = try TunnelConfig(parsing: conf(interface: "Table = off\nFwMark = off\nMTU = 1380")).renderedForWireGuardKit
        #expect(!text.contains("Table") && !text.contains("FwMark"))
        #expect(text.contains("MTU = 1380") && text.contains("DNS = 1.1.1.1"))
    }
}

@Suite struct InstallTests {
    @Test func validatesNames() {
        for good in ["office", "a.b-2", "_x"] { #expect(TunnelStore.isValidName(good)) }
        for bad in ["", "../x", "-x", ".x", "a b", "a/b", "sixteen-letters-", "a\nb", "é"] { #expect(!TunnelStore.isValidName(bad)) }
    }

    @Test func appUpdatesDoNotAskForPasswordAgain() throws {
        let root = try temporaryFolder()
        let controller = TunnelController(bundled: root.appending(path: "bundled"), installed: root)
        #expect(!controller.isInstalled)
        let helper = root.appending(path: "vnp-helper")
        FileManager.default.createFile(atPath: helper.path, contents: Data("old".utf8), attributes: [.posixPermissions: 0o755])
        #expect(controller.isInstalled) // version 1, no version file
        try Data("changed".utf8).write(to: helper)
        try "2\n".write(to: root.appending(path: "version"), atomically: true, encoding: .utf8)
        #expect(controller.isInstalled)
        try "0".write(to: root.appending(path: "version"), atomically: true, encoding: .utf8)
        #expect(!controller.isInstalled)
    }

    @Test func passesInputToProcess() async throws {
        #expect(try await Shell.run("/bin/cat", [], input: "config").output == "config")
    }
}

@Suite struct StatusTests {
    @Test func findsInterfaceAndTraffic() {
        #expect(NetworkStatus.interface(withAnyOf: ["127.0.0.1"], prefix: "lo") == "lo0")
        #expect(NetworkStatus.interface(withAnyOf: ["203.0.113.77"]) == nil)
        #expect((NetworkStatus.traffic(on: "lo0")?.received ?? 0) > 0)
    }

    @Test func unusedProfileIsNeitherActiveNorConflicting() throws {
        let config = try TunnelConfig(parsing: conf())
        let tunnel = Tunnel(name: "a", url: URL(filePath: "/x/a.conf"), config: config)
        #expect(NetworkStatus.activeInterface(for: tunnel, runFolder: "/nonexistent") == nil)
        #expect(NetworkStatus.conflictingInterface(for: tunnel, runFolder: "/nonexistent") == nil)
    }

    @Test func extractsReadableError() {
        let output = "0:10: execution error: [#] wireguard-go utun\r[+] Interface\rwg-quick: `x' already exists (1)\n"
        #expect(TunnelController.readable(output) == "wg-quick: `x' already exists")
    }

    @Test func explainsFailedLookup() {
        let output = "nodename nor servname provided, or not known: `vpn.example.com:1'\nConfiguration parsing error"
        #expect(TunnelController.readable(output).hasPrefix("Could not find the server"))
    }

    @Test func quotesForShell() async throws {
        let nasty = "a'b $(id) \"c\""
        #expect(try await Shell.run("/bin/sh", ["-c", "printf %s " + Shell.quote(nasty)]).output == nasty)
    }
}

/// Runs the real helper.sh against a fake wg-quick, without root.
@Suite struct HelperTests {
    private func run(_ arguments: [String], wgQuick: String, root: URL) async throws -> Shell {
        let tools = root.appending(path: "tools")
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        try? FileManager.default.createSymbolicLink(atPath: tools.appending(path: "bash").path, withDestinationPath: "/bin/bash")
        try wgQuick.write(to: tools.appending(path: "wg-quick"), atomically: true, encoding: .utf8)
        let helper = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Resources/helper.sh").standardized
        return try await Shell.run("/usr/bin/env", ["VNP_RUN_DIR=\(root.path)", "CALLS=\(root.path)/calls",
                                                    "/bin/bash", helper.path, tools.path] + arguments)
    }

    @Test func upReturnsWhileWgQuickStaysInForeground() async throws {
        let root = try temporaryFolder()
        let start = Date()
        let result = try await run(["up", "/x y/a.conf"], wgQuick: "echo '[+] Backgrounding route monitor' >&2; sleep 8", root: root)
        #expect(result.status == 0, "\(result.output)")
        #expect(Date().timeIntervalSince(start) < 5)
    }

    @Test func upReportsFailure() async throws {
        let result = try await run(["up", "/x/a.conf"], wgQuick: "echo 'wg-quick: boom' >&2; exit 1", root: temporaryFolder())
        #expect(result.status == 1)
        #expect(result.output.contains("boom"))
    }

    @Test func switchStopsPreviousFirst() async throws {
        let root = try temporaryFolder()
        try "utun0\n".write(to: root.appending(path: "old.name"), atomically: true, encoding: .utf8)
        let script = "echo \"$1 $2\" >> \"$CALLS\"; echo '[+] Backgrounding route monitor' >&2"
        let result = try await run(["up", "/x/new.conf", "/x/old.conf"], wgQuick: script, root: root)
        #expect(result.status == 0, "\(result.output)")
        #expect(try String(contentsOf: root.appending(path: "calls"), encoding: .utf8) == "down /x/old.conf\nup /x/new.conf\n")
    }

    @Test func removesLeftoversOfCrashedTunnelOnly() async throws {
        let root = try temporaryFolder()
        let manager = FileManager.default
        try "utun9999\n".write(to: root.appending(path: "a.name"), atomically: true, encoding: .utf8)
        try "".write(to: root.appending(path: "utun9999.sock"), atomically: true, encoding: .utf8)
        try "".write(to: root.appending(path: "utun1.sock"), atomically: true, encoding: .utf8)
        let result = try await run(["down", "/x/a.conf"], wgQuick: "exit 1", root: root)
        #expect(result.status == 0, "\(result.output)")
        #expect(!manager.fileExists(atPath: root.appending(path: "a.name").path))
        #expect(!manager.fileExists(atPath: root.appending(path: "utun9999.sock").path))
        #expect(manager.fileExists(atPath: root.appending(path: "utun1.sock").path))
    }
}
