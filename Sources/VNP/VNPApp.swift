import SwiftUI

@main
struct VNPApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            PanelView(model: delegate.model).background(WindowFinder(panel: delegate.panel))
        } label: {
            MenuBarLabel(model: delegate.model)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MenuBarLabel: View {
    @ObservedObject var model: AppModel
    @StateObject private var motion = LogoMotion()

    var body: some View {
        Image(nsImage: Logo.menuBarImage(motion.position))
            .accessibilityLabel(description)
            .onAppear { motion.move(to: target) }
            .onChange(of: target) { motion.move(to: $1) }
    }

    private var target: CGFloat {
        switch model.active?.status {
        case .connected: Logo.on
        case .connecting, .reasserting: Logo.connecting
        default: Logo.off
        }
    }

    private var description: String {
        switch target {
        case Logo.on: "VNP: connected"
        case Logo.connecting: "VNP: connecting"
        default: "VNP: disconnected"
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    let panel = PanelWindow()
    private var hasLaunched = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isQuiet = startedQuietly
        panel.onChange = { [model] in model.isPanelOpen = $0 }
        panel.start()
        model.isWindowInUse = { [panel] in !panel.mayRestart }
        hasLaunched = true
        // The menu bar places the icon a moment after launch, and the window hangs under it.
        if !isQuiet { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [panel] in panel.open() } }
    }

    /// Opened again from Finder or Spotlight.
    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        panel.open()
        return false
    }

    /// Config files opened with VNP from Finder.
    func application(_ application: NSApplication, open urls: [URL]) {
        model.importFiles(urls.filter(\.isFileURL))
        // So that the result can be seen. A launch opens the window itself.
        if hasLaunched { panel.open() }
    }

    /// Started by macOS at login or by an update, not by a person: no window then.
    private var startedQuietly: Bool {
        if CommandLine.arguments.contains(Updater.quietly) { return true }
        let event = NSAppleEventManager.shared().currentAppleEvent
        return event?.eventID == kAEOpenApplication
            && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }
}
