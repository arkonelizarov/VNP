import AppKit
import SwiftUI
import VNPCore

/// VNP's own window under the menu bar icon: opens and closes it, and knows when it was last used.
/// SwiftUI has no calls for that.
@MainActor
final class PanelWindow {
    private weak var window: NSWindow?
    private var observation: NSKeyValueObservation?
    private var events: Any?
    private var wasOpen = false
    private var lastUsed = ProcessInfo.processInfo.systemUptime
    var onChange: (_ isOpen: Bool) -> Void = { _ in }

    var isOpen: Bool { window?.isVisible ?? false }

    /// Nobody is using the window or answering a question, so a restart disturbs nobody.
    var mayRestart: Bool {
        Idle.mayRestart(isWindowOpen: isOpen, untouched: ProcessInfo.processInfo.systemUptime - lastUsed, isAsking: NSApp.modalWindow != nil)
    }

    /// A local monitor gets only what is sent to VNP itself, never what goes to other apps.
    func start() {
        events = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel, .mouseMoved]) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) ?? false } ? nil : event
        }
    }

    func open() { if !isOpen { clickIcon() } }

    /// True when the event is dealt with: Escape closes the window, but not a dialog in front of it.
    private func handle(_ event: NSEvent) -> Bool {
        lastUsed = ProcessInfo.processInfo.systemUptime
        guard event.type == .keyDown, event.keyCode == 53, isOpen, event.window === window else { return false }
        clickIcon()
        return true
    }

    /// Clicking the icon is the only way to open or close the window so that the icon agrees.
    private func clickIcon() {
        func button(in view: NSView?) -> NSStatusBarButton? {
            view as? NSStatusBarButton ?? view?.subviews.lazy.compactMap { button(in: $0) }.first
        }
        NSApp.windows.lazy.compactMap { button(in: $0.contentView) }.first?.performClick(nil)
    }

    fileprivate func watch(_ window: NSWindow) {
        self.window = window
        observation = window.observe(\.isVisible, options: [.initial, .new]) { [weak self] _, _ in
            // Not during the change itself: SwiftUI may be updating its views.
            Task { @MainActor in self?.report() }
        }
    }

    private func report() {
        guard isOpen != wasOpen else { return }
        wasOpen = isOpen
        lastUsed = ProcessInfo.processInfo.systemUptime
        onChange(isOpen)
    }
}

/// Put behind the content of the window, it tells which window that is.
struct WindowFinder: NSViewRepresentable {
    let panel: PanelWindow

    func makeNSView(context: Context) -> NSView { Finder(panel) }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class Finder: NSView {
        private let panel: PanelWindow

        init(_ panel: PanelWindow) {
            self.panel = panel
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { panel.watch(window) }
        }
    }
}
