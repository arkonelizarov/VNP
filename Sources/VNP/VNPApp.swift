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

    var body: some View {
        Image(nsImage: Logo.menuBarImage(state))
    }

    private var state: Logo.State {
        switch model.active?.status {
        case .connected: .on
        case .connecting, .reasserting: .connecting
        default: .off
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
