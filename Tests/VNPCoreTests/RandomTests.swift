import Foundation
import Testing
@testable import VNPCore
@testable import WireGuardConfig

/// Numbers that look random but are the same for the same seed (SplitMix64).
private struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Whatever comes from outside is either understood or refused: no crash, no endless work, nothing in between.
///
/// Every run uses other data. To repeat one, pass the seed it printed: `TEST_RUNNER_VNP_SEED=123 scripts/build.sh --test`.
/// `TEST_RUNNER_VNP_ROUNDS=100` makes the run that many times longer.
@Suite struct RandomTests {
    private let seed: UInt64
    private let rounds: Int
    private var hint: Comment { "Repeat with TEST_RUNNER_VNP_SEED=\(seed)" }

    init() {
        let environment = ProcessInfo.processInfo.environment
        seed = environment["VNP_SEED"].flatMap(UInt64.init) ?? .random(in: 0...999_999_999)
        rounds = environment["VNP_ROUNDS"].flatMap(Int.init) ?? 1
        // Also before a crash, which leaves no time to say it later.
        print("VNP_SEED=\(seed)")
    }

    private static let pieces = [
        "PrivateKey", "Address", "DNS", "MTU", "Table", "FwMark", "ListenPort", "PublicKey", "PresharedKey", "AllowedIPs", "Endpoint",
        "PersistentKeepalive", "SaveConfig", "PostUp", "preup", "Jc", "[Interface]", "[Peer]", "[", "]", "=", " = ", ",", ":", "/", "#", "\n", "\r\n",
        "\r", "\t", " ", "\0", "\u{1B}", "\u{7F}", "\u{85}", "\u{A0}", "\u{200B}", "\u{2028}", "\u{202E}", "\u{FEFF}", "\u{301}", "🙂", "٣", "-1", "0", "00",
        "65535", "65536", "99999999999999999999", "0x10", "off", "auto", "0.0.0.0/0", "::/0", "10.0.0.1/33", "fe80::1%en0", "[::1]:1", "::ffff:1.2.3.4",
        "vpn.example.com:51820", "$(id)", "`id`", "../x", key, String(repeating: "a", count: 300),
    ]

    private static let lines = [
        "MTU = 1380", "Table = off", "FwMark = 0x10", "ListenPort = 0", "DNS = 8.8.8.8 home.example", "PresharedKey = \(key)", "PersistentKeepalive = 25",
        "PersistentKeepalive = off", "AllowedIPs = 10.0.0.0/8", "Address = 10.0.0.3", "Endpoint = 203.0.113.1:1", "PostUp = id", "[Peer]", "[Interface]",
    ]

    /// A good config with a few things broken, so that most of them get far into the parser.
    private static func config(_ dice: inout Dice) -> String {
        var text = conf()
        for _ in 0..<Int.random(in: 1...5, using: &dice) {
            if Bool.random(using: &dice) {
                var all = text.components(separatedBy: "\n")
                let index = all.indices.randomElement(using: &dice)!
                switch Int.random(in: 0...3, using: &dice) {
                case 0: all.remove(at: index)
                case 1: all.insert(all[index], at: all.indices.randomElement(using: &dice)!)
                case 2: all.swapAt(index, all.indices.randomElement(using: &dice)!)
                default: all.insert(lines.randomElement(using: &dice)!, at: index)
                }
                text = all.joined(separator: "\n")
            } else {
                let start = text.index(text.startIndex, offsetBy: Int.random(in: 0...text.count, using: &dice))
                let end = text.index(start, offsetBy: Int.random(in: 0...3, using: &dice), limitedBy: text.endIndex) ?? text.endIndex
                text.replaceSubrange(start..<end, with: Bool.random(using: &dice) ? pieces.randomElement(using: &dice)! : "")
            }
        }
        return text
    }

    @Test(.timeLimit(.minutes(10))) func understandsOrRefusesConfigs() throws {
        var dice = Dice(state: seed), accepted = 0
        let known = ["PrivateKey", "ListenPort", "FwMark", "Address", "DNS", "MTU", "Table", "PublicKey", "PresharedKey", "AllowedIPs", "Endpoint", "PersistentKeepalive"]
        for round in 0..<3000 * rounds {
            let text = Self.config(&dice)
            let config: TunnelConfig
            do { config = try TunnelConfig(parsing: text) } catch {
                #expect(error is ConfigError, hint)
                continue
            }
            accepted += 1
            // What is saved means the same when it is read again, and holds nothing but known settings.
            let saved = config.rendered
            #expect((try? TunnelConfig(parsing: saved)) == config, hint)
            for line in saved.components(separatedBy: "\n") where !line.isEmpty && line != "[Interface]" && line != "[Peer]" {
                #expect(known.contains { line.hasPrefix($0 + " = ") }, hint)
            }
            // What VNP accepts must also connect. Otherwise the person would learn about a mistake only then.
            do { _ = try TunnelConfiguration(fromWgQuickConfig: config.renderedForWireGuardKit) } catch {
                Issue.record("\(hint), round \(round): WireGuard refuses what VNP accepts (\(error)):\n\(saved)")
                return
            }
        }
        // Otherwise the test would look only at refusals.
        #expect(accepted > 100 * rounds, hint)
    }

    @Test(.timeLimit(.minutes(10))) func understandsOrRefusesAnswersFromGitHub() {
        var dice = Dice(state: seed)
        let good = Array(#"{"tag_name":"v0.6.0","assets":[{"name":"VNP.zip","size":1700000,"browser_download_url":"https://example.com/VNP.zip"}]}"#.utf8)
        let pieces = ["-1", "1e99", "99999999999999999999", "null", "[]", "{}", "\"", "http:", "file:", "..", "v", "\u{0}", "\\u0000"].map { Array($0.utf8) }
        for _ in 0..<3000 * rounds {
            var bytes = good
            for _ in 0..<Int.random(in: 1...3, using: &dice) {
                let start = Int.random(in: 0...bytes.count, using: &dice), end = min(bytes.count, start + Int.random(in: 0...4, using: &dice))
                bytes.replaceSubrange(start..<end, with: Bool.random(using: &dice) ? pieces.randomElement(using: &dice)! : [UInt8.random(in: 0...255, using: &dice)])
            }
            guard let release = try? Release(json: Data(bytes)) else { continue }
            #expect(release.zip.scheme == "https" && (1...Release.maxSize).contains(release.size), hint)
            #expect(Version(release.version.description) == release.version, hint)
        }
    }

    @Test(.timeLimit(.minutes(10))) func unpacksOrRefusesDamagedDownloads() async throws {
        var dice = Dice(state: seed)
        let folder = FileManager.default.temporaryDirectory.appending(path: "vnp-" + UUID().uuidString), app = folder.appending(path: "VNP.app")
        // A damaged archive may say that nobody can open what was in it.
        func remove(_ folder: URL) throws {
            try run("/bin/chmod", "-R", "u+rwx", folder.path)
            try FileManager.default.removeItem(at: folder)
        }
        defer { try? remove(folder) }
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        try Data(count: 20_000).write(to: app.appending(path: "zeros"))
        try Data((0..<2000).map { _ in UInt8.random(in: 0...255, using: &dice) }).write(to: app.appending(path: "noise"))
        let zip = folder.appending(path: "VNP.zip"), out = folder.appending(path: "out")
        try run("/usr/bin/ditto", "-c", "-k", "--keepParent", app.path, zip.path)
        let good = try Data(contentsOf: zip), before = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        for _ in 0..<40 * rounds {
            var bytes = good
            if Bool.random(using: &dice) { bytes = bytes.prefix(Int.random(in: 0..<good.count, using: &dice)) }
            for _ in 0..<Int.random(in: 0...4, using: &dice) where !bytes.isEmpty {
                bytes[bytes.indices.randomElement(using: &dice)!] = UInt8.random(in: 0...255, using: &dice)
            }
            try bytes.write(to: zip)
            do { try await Unpack.zip(zip, to: out, maxSize: 1_000_000, timeout: .seconds(20)) } catch {
                #expect(error is Unpack.Failure, hint)
            }
            try remove(out)
            #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == before, hint)
        }
    }
}

func run(_ tool: String, _ arguments: String..., in folder: URL? = nil) throws {
    let process = Process()
    process.executableURL = URL(filePath: tool)
    process.arguments = arguments
    process.currentDirectoryURL = folder
    process.standardOutput = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
    #expect(process.terminationStatus == 0)
}
