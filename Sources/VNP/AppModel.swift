import AppKit
import ServiceManagement
import UniformTypeIdentifiers
import VNPCore

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var tunnels: [Tunnel] = []
    @Published private(set) var active: Tunnel?
    @Published private(set) var traffic: Traffic?
    @Published private(set) var busy: String?
    /// Another VPN currently carrying internet traffic.
    @Published private(set) var otherVPN: String?
    @Published var message: String?
    @Published var selectedName: String? {
        didSet { UserDefaults.standard.set(selectedName, forKey: "selected") }
    }

    private let store = TunnelStore.standard
    private let controller = TunnelController(bundled: Bundle.main.bundleURL.appending(path: "Contents/Resources/helper"))

    @Published private(set) var isSetUp = false

    /// Open VNP at login.
    @Published var autoLaunch: Bool {
        didSet {
            UserDefaults.standard.set(autoLaunch, forKey: "autoLaunch")
            updateLoginItem()
        }
    }
    /// The one server that connects when VNP opens and reconnects after drops.
    @Published private(set) var autoConnectName: String? {
        didSet { UserDefaults.standard.set(autoConnectName ?? "", forKey: "autoConnectServer") }
    }
    /// Set when the user disconnects or picks another server, so auto-connect never fights them.
    private var isAutoConnectPaused = false
    private var isOnline = false
    private var retryDelay: TimeInterval = 5
    private var nextAttempt = Date.distantPast

    var selected: Tunnel? { tunnels.first { $0.name == selectedName } ?? tunnels.first }

    init() {
        selectedName = UserDefaults.standard.string(forKey: "selected")
        autoLaunch = UserDefaults.standard.object(forKey: "autoLaunch") as? Bool ?? true
        // On by default for the server in use; an empty string means the user turned it off.
        let saved = UserDefaults.standard.string(forKey: "autoConnectServer") ?? selectedName
        autoConnectName = saved?.isEmpty == false ? saved : nil
        tunnels = store.load()
        isSetUp = controller.isInstalled
        updateLoginItem()
        Task { [weak self] in
            while let self {
                await self.refresh()
                self.reconnectIfNeeded()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    func refresh() async {
        var interface: String?
        let running = tunnels.first { tunnel in
            interface = NetworkStatus.activeInterface(for: tunnel)
            return interface != nil
        }
        if active != running { active = running }
        if running != nil, busy == nil {
            retryDelay = 5
            nextAttempt = .distantPast
        }
        let counters = interface.flatMap(NetworkStatus.traffic)
        if traffic != counters { traffic = counters }

        let route = await NetworkStatus.internetInterface()
        isOnline = route != nil
        let other = route.flatMap { $0.hasPrefix("utun") && $0 != interface ? $0 : nil }
        if otherVPN != other { otherVPN = other }
    }

    // MARK: - Connection

    func toggle() {
        if let active { disconnect(active) } else if let selected { connect(selected) }
    }

    func connect(_ tunnel: Tunnel) {
        selectedName = tunnel.name
        let current = active
        guard current != tunnel else { return }
        // Two clients with one key and address would break each other's connection.
        if NetworkStatus.conflictingInterface(for: tunnel) != nil {
            message = "This profile is already connected in another app, such as WireGuard. Disconnect it there first."
            return
        }
        isAutoConnectPaused = tunnel.name != autoConnectName
        perform("Connecting…") { controller in
            if !controller.isInstalled { try await controller.install() }
            try await controller.up(tunnel, replacing: current)
        }
    }

    private func disconnect(_ tunnel: Tunnel) {
        isAutoConnectPaused = true
        perform("Disconnecting…") { controller in
            if !controller.isInstalled { try await controller.install() }
            try await controller.down(tunnel)
        }
    }

    func setAutoConnect(_ isOn: Bool, for tunnel: Tunnel) {
        autoConnectName = isOn ? tunnel.name : nil
        isAutoConnectPaused = false
        retryDelay = 5
        nextAttempt = .distantPast
    }

    /// Installs the root helper. Does not touch a running tunnel.
    func setUp() {
        perform("Setting up…") { try await $0.install() }
    }

    /// Runs after every status refresh. Never shows a password prompt by itself.
    private func reconnectIfNeeded() {
        guard !isAutoConnectPaused, isSetUp, busy == nil, active == nil, isOnline, Date() >= nextAttempt,
              let tunnel = tunnels.first(where: { $0.name == autoConnectName }),
              NetworkStatus.conflictingInterface(for: tunnel) == nil else { return }
        nextAttempt = Date().addingTimeInterval(retryDelay)
        retryDelay = min(retryDelay * 2, 60)
        perform("Connecting…") { try await $0.up(tunnel, replacing: nil) }
    }

    private func updateLoginItem() {
        let service = SMAppService.mainApp
        do {
            if autoLaunch, service.status != .enabled { try service.register() }
            if !autoLaunch, service.status == .enabled { try service.unregister() }
        } catch {
            message = "Could not change the login item: \(error.localizedDescription)"
        }
    }

    private func perform(_ title: String, _ action: @escaping @Sendable (TunnelController) async throws -> Void) {
        guard busy == nil else { return }
        busy = title
        message = nil
        Task {
            do { try await action(controller) }
            catch TunnelError.cancelled { isAutoConnectPaused = true }
            catch { message = error.localizedDescription }
            // The interface appears and disappears a moment after wg-quick returns.
            try? await Task.sleep(for: .milliseconds(400))
            await refresh()
            isSetUp = controller.isInstalled
            busy = nil
        }
    }

    // MARK: - Configs

    func importFiles() {
        let panel = NSOpenPanel()
        panel.title = "Import WireGuard Config"
        panel.prompt = "Import"
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [UTType(filenameExtension: "conf") ?? .data, .plainText]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            do { try add(String(contentsOf: url, encoding: .utf8), name: url.deletingPathExtension().lastPathComponent) }
            catch { message = "\(url.lastPathComponent): \(error.localizedDescription)" }
        }
    }

    func importClipboard() {
        guard let text = NSPasteboard.general.string(forType: .string) else {
            message = "There is no text on the clipboard."
            return
        }
        do {
            _ = try TunnelConfig(parsing: text)
            guard let name = askName() else { return }
            try add(text, name: name)
            // The config holds a private key: do not leave it on the clipboard.
            NSPasteboard.general.clearContents()
        } catch { message = error.localizedDescription }
    }

    private func askName() -> String? {
        let field = NSTextField(string: "WireGuard")
        field.frame = NSRect(x: 0, y: 0, width: 230, height: 24)
        let alert = NSAlert()
        alert.messageText = "Name this connection"
        alert.informativeText = "Up to 15 letters and digits. The clipboard holds your private key, so it will be cleared after adding."
        alert.accessoryView = field
        alert.addButton(withTitle: "Add")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn ? field.stringValue : nil
    }

    private func add(_ text: String, name: String) throws {
        message = nil
        let config = try TunnelConfig(parsing: text)
        let tunnel = try store.add(config, suggestedName: name)
        tunnels = store.load()
        selectedName = tunnel.name
        if config.hadScripts {
            message = "“\(tunnel.name)” was added without its PostUp/PostDown scripts. VNP does not run them."
        }
    }

    func remove(_ tunnel: Tunnel) {
        guard tunnel != active else {
            message = "Disconnect “\(tunnel.name)” first."
            return
        }
        let alert = NSAlert()
        alert.messageText = "Delete “\(tunnel.name)”?"
        alert.informativeText = "The config and its private key will be moved to the Trash."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        if autoConnectName == tunnel.name { autoConnectName = nil }
        do { try store.remove(tunnel) } catch { message = error.localizedDescription }
        tunnels = store.load()
    }

    func quit() {
        if let active {
            let alert = NSAlert()
            alert.messageText = "“\(active.name)” will stay connected"
            alert.informativeText = "The tunnel keeps running without VNP. To turn it off, click Disconnect first."
            alert.addButton(withTitle: "Quit Anyway")
            alert.addButton(withTitle: "Cancel")
            NSApp.activate(ignoringOtherApps: true)
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        NSApp.terminate(nil)
    }
}
