import AppKit
import SwiftUI

/// Something the user should know, shown where it happened: in the server's row, or in the header.
struct Notice: Equatable {
    var server: String?
    let text: String
}

/// Tells whether the window this view is in is open. SwiftUI does not say that about a menu bar window.
struct WindowObserver: NSViewRepresentable {
    let onChange: @MainActor (Bool) -> Void

    func makeNSView(context: Context) -> ObservingView { ObservingView() }
    func updateNSView(_ view: ObservingView, context: Context) { view.onChange = onChange }

    final class ObservingView: NSView {
        var onChange: @MainActor (Bool) -> Void = { _ in }
        private var observation: NSKeyValueObservation?
        private var last = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observation = window?.observe(\.isVisible, options: [.initial, .new]) { [weak self] window, _ in
                // AppKit changes windows on the main thread only.
                MainActor.assumeIsolated {
                    let isVisible = window.isVisible
                    // Not during the change itself: SwiftUI may be updating its views.
                    Task { self?.report(isVisible) }
                }
            }
            if window == nil { Task { @MainActor in self.report(false) } }
        }

        private func report(_ isVisible: Bool) {
            guard isVisible != last else { return }
            last = isVisible
            onChange(isVisible)
        }
    }
}
