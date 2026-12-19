import Combine
import SwiftUI

/// The menu bar icon and the window under it. SwiftUI's own `MenuBarExtra` cannot be opened by the app itself.
@main
@MainActor
final class VNPApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private static let shared = VNPApp()
    private let model = AppModel()
    private let motion = LogoMotion()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private lazy var panel = PanelWindow(model: model)
    private var watching: Set<AnyCancellable> = []
    private var lastClosed = ContinuousClock.now - .seconds(1)
    private var hasLaunched = false

    static func main() {
        NSApplication.shared.delegate = shared
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isQuiet = startedQuietly
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on: .leftMouseDown)
        motion.$position.sink { [item] in item.button?.image = Logo.menuBarImage($0) }.store(in: &watching)
        model.$servers.sink { [weak self] in self?.updateIcon($0) }.store(in: &watching)
        panel.delegate = self
        panel.onClose = { [weak self] in self?.hide() }
        model.isWindowInUse = { [panel] in !panel.mayRestart }
        hasLaunched = true
        // The menu bar places the icon a moment after launch, and the window hangs under it.
        if !isQuiet { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.show() } }
    }

    /// Opened again from Finder or Spotlight.
    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        show()
        return false
    }

    /// Config files opened with VNP from Finder.
    func application(_ application: NSApplication, open urls: [URL]) {
        model.importFiles(urls.filter(\.isFileURL), isAsking: true)
        // So that the result can be seen. A launch opens the window itself.
        if hasLaunched { show() }
    }

    /// Started by macOS at login or by an update, not by a person: no window then.
    private var startedQuietly: Bool {
        if CommandLine.arguments.contains(Updater.quietly) { return true }
        let event = NSAppleEventManager.shared().currentAppleEvent
        return event?.eventID == kAEOpenApplication
            && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    private func updateIcon(_ servers: [Server]) {
        let (position, state) = switch servers.first(where: \.isOn)?.status {
        case .connected: (Logo.on, "connected")
        case .connecting, .reasserting: (Logo.connecting, "connecting")
        default: (Logo.off, "disconnected")
        }
        motion.move(to: position)
        item.button?.setAccessibilityLabel("VNP: \(state)")
    }

    // MARK: - Window

    @objc private func toggle() {
        if panel.isVisible { return hide() }
        // The click on the icon may already have closed the window by taking the keyboard from it.
        if .now - lastClosed > .milliseconds(200) { show() }
    }

    private func show() {
        guard !panel.isVisible else { return panel.makeKeyAndOrderFront(nil) }
        guard let icon = item.button?.window?.frame, let screen = item.button?.window?.screen ?? .main else { return }
        model.isPanelOpen = true
        panel.open(below: icon, on: screen)
    }

    private func hide() {
        guard panel.isVisible else { return }
        lastClosed = .now
        panel.orderOut(nil)
        model.isPanelOpen = false
    }

    /// A click elsewhere closes the window.
    func windowDidResignKey(_ notification: Notification) { hide() }
}
