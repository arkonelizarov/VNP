import SwiftUI

@main
struct VNPApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            PanelView(model: delegate.model)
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

    /// Config files opened with VNP from Finder.
    func application(_ application: NSApplication, open urls: [URL]) {
        model.importFiles(urls.filter(\.isFileURL))
    }
}
