import SwiftUI

@main
struct VNPApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            PanelView(model: model)
        } label: {
            Image(nsImage: Logo.menuBarImage(connected: model.active != nil))
        }
        .menuBarExtraStyle(.window)
    }
}
