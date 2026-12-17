import Foundation

public struct Tunnel: Identifiable, Equatable, Sendable {
    /// Also the wg-quick interface name, hence at most 15 ASCII characters.
    public let name: String
    public let url: URL
    public let config: TunnelConfig
    public var id: String { name }
}

/// Configs live as 0600 files in a 0700 folder: wg-quick can only read files.
public struct TunnelStore: Sendable {
    public let folder: URL

    public init(folder: URL) { self.folder = folder }

    public static var standard: TunnelStore {
        TunnelStore(folder: URL.applicationSupportDirectory.appending(path: "VNP/Tunnels"))
    }

    public func load() -> [Tunnel] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { $0.pathExtension == "conf" }
            .compactMap { url in
                guard let text = try? String(contentsOf: url, encoding: .utf8),
                      let config = try? TunnelConfig(parsing: text),
                      Self.isValidName(url.deletingPathExtension().lastPathComponent) else { return nil }
                return Tunnel(name: url.deletingPathExtension().lastPathComponent, url: url, config: config)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public func add(_ config: TunnelConfig, suggestedName: String) throws -> Tunnel {
        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let base = Self.interfaceName(from: suggestedName)
        var name = base
        var counter = 2
        while manager.fileExists(atPath: folder.appending(path: "\(name).conf").path) {
            let suffix = "-\(counter)"
            name = base.prefix(15 - suffix.count) + suffix
            counter += 1
        }
        let url = folder.appending(path: "\(name).conf")
        guard manager.createFile(atPath: url.path, contents: Data(config.rendered.utf8),
                                 attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return Tunnel(name: name, url: url, config: config)
    }

    public func remove(_ tunnel: Tunnel) throws {
        try FileManager.default.trashItem(at: tunnel.url, resultingItemURL: nil)
    }

    public static func isValidName(_ name: String) -> Bool {
        name.wholeMatch(of: /[A-Za-z0-9_][A-Za-z0-9_=+.\-]{0,14}/) != nil
    }

    static func interfaceName(from raw: String) -> String {
        let latin = raw.applyingTransform(StringTransform("Any-Latin; Latin-ASCII"), reverse: false) ?? raw
        let mapped = latin.map { c -> Character in
            c.isASCII && (c.isLetter || c.isNumber || "_-.".contains(c)) ? c : "-"
        }
        let name = String(mapped).split(separator: "-").joined(separator: "-")
            .trimmingCharacters(in: CharacterSet(charactersIn: "-."))
            .prefix(15)
        return name.isEmpty ? "tunnel" : String(name)
    }
}
