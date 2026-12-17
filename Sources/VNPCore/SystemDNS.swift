import Foundation

/// Switches the Mac's DNS to the VPN's and back.
///
/// wg-quick can do this too, but its background monitor races with itself on disconnect and may
/// leave the VPN's DNS in place, which breaks the internet and the next connection. Here the
/// original settings are saved to a file first, so they survive crashes and restarts.
public struct SystemDNS {
    struct Settings: Codable, Equatable {
        var servers: [String]
        var search: [String]
    }

    let file: URL
    /// Runs networksetup with the given arguments and returns its output.
    let networksetup: ([String]) -> String

    public init(file: URL, networksetup: @escaping ([String]) -> String) {
        self.file = file
        self.networksetup = networksetup
    }

    /// Call once the tunnel is up.
    public func apply(servers: [String], search: [String]) throws {
        guard !servers.isEmpty else { return }
        var saved = load()
        for service in services() where saved[service] == nil { saved[service] = current(service) }
        try JSONEncoder().encode(saved).write(to: file, options: .atomic)
        for service in saved.keys { set(Settings(servers: servers, search: search), on: service) }
    }

    /// Call after disconnecting and before connecting. `vpnServers` left behind without a saved
    /// original (by wg-quick or an older version) are reset to automatic.
    public func restore(vpnServers: [String]) {
        let saved = load()
        for service in services() {
            let now = current(service)
            if let original = saved[service] {
                let wanted = original.servers == vpnServers ? Settings(servers: [], search: []) : original
                if now != wanted { set(wanted, on: service) }
            } else if !vpnServers.isEmpty, now.servers == vpnServers {
                set(Settings(servers: [], search: []), on: service)
            }
        }
        try? FileManager.default.removeItem(at: file)
    }

    private func load() -> [String: Settings] {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([String: Settings].self, from: $0) } ?? [:]
    }

    private func lines(_ arguments: [String]) -> [String] {
        networksetup(arguments).split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private func services() -> [String] {
        // The first line is an explanation; "*" marks disabled services.
        lines(["-listallnetworkservices"]).dropFirst().map { $0.hasPrefix("*") ? String($0.dropFirst()) : $0 }
    }

    private func current(_ service: String) -> Settings {
        // "There aren't any ... set on X." means empty; real values have no spaces.
        func values(_ flag: String) -> [String] { lines([flag, service]).filter { !$0.contains(" ") } }
        return Settings(servers: values("-getdnsservers"), search: values("-getsearchdomains"))
    }

    private func set(_ settings: Settings, on service: String) {
        _ = networksetup(["-setdnsservers", service] + (settings.servers.isEmpty ? ["Empty"] : settings.servers))
        _ = networksetup(["-setsearchdomains", service] + (settings.search.isEmpty ? ["Empty"] : settings.search))
    }
}
