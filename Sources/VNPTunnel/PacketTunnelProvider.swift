import NetworkExtension
import os
import VNPCore

/// Started by macOS for each connection. macOS owns the interface, routes and DNS, and removes
/// them when the tunnel ends for any reason.
final class PacketTunnelProvider: NEPacketTunnelProvider {
    private let log = Logger(subsystem: "VNP", category: "tunnel")
    private lazy var adapter = WireGuardAdapter(with: self) { [log] level, message in
        // Messages may name the server, so they stay private in the system log.
        if level == .error { log.error("\(message, privacy: .private)") } else { log.debug("\(message, privacy: .private)") }
    }

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        let configuration: TunnelConfiguration
        do {
            guard let reference = (protocolConfiguration as? NETunnelProviderProtocol)?.passwordReference else {
                throw TunnelError.failed("The VPN profile has no config.")
            }
            let config = try TunnelConfig(parsing: TunnelKeychain.load(reference: reference))
            configuration = try TunnelConfiguration(fromWgQuickConfig: config.renderedForWireGuardKit)
        } catch {
            log.error("Invalid config: \(error.localizedDescription, privacy: .public)")
            return completionHandler(error)
        }
        adapter.start(tunnelConfiguration: configuration) { [log] error in
            guard let error else { return completionHandler(nil) }
            let text = switch error {
            case .dnsResolution: "Could not find the server. Check your internet connection."
            case .setNetworkSettings(let reason): "macOS rejected the network settings: \(reason.localizedDescription)"
            case .startWireGuardBackend(let code): "WireGuard did not start (\(code))."
            case .cannotLocateTunnelFileDescriptor, .invalidState: "Could not open the tunnel."
            }
            log.error("\(text, privacy: .public)")
            completionHandler(TunnelError.failed(text))
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        adapter.stop { _ in
            completionHandler()
            // Same workaround as the official app: macOS keeps a stopped provider process around.
            exit(0)
        }
    }

    /// The app asks for live counters and the last handshake.
    override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)?) {
        adapter.getRuntimeConfiguration { completionHandler?($0.map(TunnelStatistics.init(runtime:)).flatMap { try? JSONEncoder().encode($0) }) }
    }
}
