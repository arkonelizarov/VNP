// A stand-in for AppModel with example servers, so the real panel can be drawn for the README.
import AppKit
@preconcurrency import NetworkExtension
import VNPCore

struct Server: Identifiable, Equatable {
    let name: String
    let endpoint: String
    let status: NEVPNStatus
    let isAutoConnect: Bool
    var id: String { name }
    var isOn: Bool { [.connected, .connecting, .reasserting].contains(status) }
}

@MainActor final class AppModel: ObservableObject {
    static var count = 1
    static var connected = true
    @Published var servers = Array([
        Server(name: "Home", endpoint: "vpn.example.com:51820", status: connected ? .connected : .disconnected, isAutoConnect: true),
        Server(name: "Office", endpoint: "office.example.com:51820", status: .disconnected, isAutoConnect: false),
    ].prefix(count))
    @Published var statistics: TunnelStatistics? = !connected ? nil : TunnelStatistics(runtime: "rx_bytes=48200000\ntx_bytes=6100000\nlast_handshake_time_sec=1700000000")
    @Published var notice: Notice?
    var isPanelOpen = false
    @Published var autoLaunch = true
    @Published var autoUpdate = true
    @Published var updateNote: String?
    var extensionState = ExtensionInstaller.State.ready
    var selected: Server? { servers.first }
    var active: Server? { servers.first(where: \.isOn) }
    var current: Server? { servers.first }
    var isBusy: Bool { false }
    func openExtensionSettings() {}
    func toggle() {}
    func connect(_ name: String) {}
    func importFiles() {}
    func importClipboard() {}
    func remove(_ server: Server) {}
}
