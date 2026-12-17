import Foundation
@preconcurrency import NetworkExtension

/// One VNP server as a VPN profile of macOS. The first save asks the user to allow VPN settings;
/// no administrator password is involved.
@MainActor
public final class SystemTunnel {
    public let manager: NETunnelProviderManager
    public var name: String { manager.localizedDescription ?? "" }
    public var status: NEVPNStatus { manager.connection.status }
    public var endpoint: String { manager.protocolConfiguration?.serverAddress ?? "" }
    public var isAutoConnect: Bool {
        (manager.protocolConfiguration as? NETunnelProviderProtocol)?.providerConfiguration?["autoConnect"] as? Bool ?? false
    }

    private init(_ manager: NETunnelProviderManager) { self.manager = manager }

    public static func loadAll() async throws -> [SystemTunnel] {
        try await NETunnelProviderManager.loadAllFromPreferences().map(SystemTunnel.init)
    }

    public static func add(_ config: TunnelConfig, name: String, autoConnect: Bool,
                           extensionID: String, keychainGroup: String) async throws -> SystemTunnel {
        let settings = NETunnelProviderProtocol()
        settings.providerBundleIdentifier = extensionID
        settings.serverAddress = config.endpoint ?? name
        settings.passwordReference = try TunnelKeychain.save(config.rendered, name: name, group: keychainGroup)
        settings.providerConfiguration = ["autoConnect": autoConnect]
        let manager = NETunnelProviderManager()
        manager.protocolConfiguration = settings
        manager.localizedDescription = name
        manager.isEnabled = true
        let tunnel = SystemTunnel(manager)
        do { try await tunnel.save(onDemand: autoConnect) } catch {
            try? TunnelKeychain.delete(name: name, group: keychainGroup)
            throw error
        }
        return tunnel
    }

    public func connect() async throws {
        manager.isEnabled = true
        try await save(onDemand: isAutoConnect)
        try manager.connection.startVPNTunnel()
    }

    /// On-demand would bring the tunnel right back, so it is paused until the next connect.
    public func disconnect() async throws {
        if manager.isOnDemandEnabled { try await save(onDemand: false) }
        manager.connection.stopVPNTunnel()
    }

    /// Another server was chosen: macOS must not bring this one back on its own.
    public func pauseAutoConnect() async throws {
        if manager.isOnDemandEnabled { try await save(onDemand: false) }
    }

    /// Why the last connection ended, if macOS knows.
    public func lastError() async -> String? {
        do { try await manager.connection.fetchLastDisconnectError() } catch { return error.localizedDescription }
        return nil
    }

    public func setAutoConnect(_ isOn: Bool) async throws {
        (manager.protocolConfiguration as? NETunnelProviderProtocol)?.providerConfiguration = ["autoConnect": isOn]
        manager.isEnabled = manager.isEnabled || isOn
        try await save(onDemand: isOn)
    }

    public func remove(keychainGroup: String) async throws {
        let name = name
        try await manager.removeFromPreferences()
        try TunnelKeychain.delete(name: name, group: keychainGroup)
    }

    public func statistics() async -> TunnelStatistics? {
        guard status == .connected, let session = manager.connection as? NETunnelProviderSession else { return nil }
        let data: Data? = await withCheckedContinuation { continuation in
            do { try session.sendProviderMessage(Data([0])) { continuation.resume(returning: $0) } }
            catch { continuation.resume(returning: nil) }
        }
        return data.flatMap { try? JSONDecoder().decode(TunnelStatistics.self, from: $0) }
    }

    private func save(onDemand: Bool) async throws {
        manager.onDemandRules = [NEOnDemandRuleConnect()]
        manager.isOnDemandEnabled = onDemand
        try await manager.saveToPreferences()
        // A profile must be loaded again before it can be started.
        try await manager.loadFromPreferences()
    }
}
