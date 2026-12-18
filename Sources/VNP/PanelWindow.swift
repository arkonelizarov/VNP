import AppKit
import SwiftUI
import VNPCore

/// The window under the menu bar icon. It takes the keyboard without making VNP the app in front.
final class PanelWindow: NSPanel {
    var onClose: () -> Void = {}
    private var lastUsed = ProcessInfo.processInfo.systemUptime
    private var sizing: NSKeyValueObservation?
    private var top = NSPoint.zero

    init(model: AppModel) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        let shape = RoundedRectangle(cornerRadius: 12)
        let controller = NSHostingController(rootView: PanelView(model: model).clipShape(shape)
            .overlay(shape.strokeBorder(.primary.opacity(0.12), lineWidth: 0.5)))
        controller.sizingOptions = .preferredContentSize
        contentViewController = controller
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .statusBar
        // Panels hide by default when another app comes to the front.
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
        sizing = controller.observe(\.preferredContentSize) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.fit() }
        }
    }

    /// Nobody is using the window or answering a question, so a restart disturbs nobody.
    var mayRestart: Bool {
        Idle.mayRestart(isWindowOpen: isVisible, untouched: ProcessInfo.processInfo.systemUptime - lastUsed, isAsking: NSApp.modalWindow != nil)
    }

    func open(below icon: NSRect, on screen: NSScreen) {
        lastUsed = ProcessInfo.processInfo.systemUptime
        let area = screen.visibleFrame, width = size.width
        top = NSPoint(x: min(max(icon.midX - width / 2, area.minX + 8), area.maxX - width - 8), y: min(icon.minY, area.maxY) - 6)
        fit()
        makeKeyAndOrderFront(nil)
    }

    private var size: NSSize { contentViewController?.view.fittingSize ?? .zero }

    /// Servers come and go. The window grows downwards: its top stays where it is.
    private func fit() {
        let size = size
        guard size.width > 0 else { return }
        setFrame(NSRect(x: top.x, y: top.y - size.height, width: size.width, height: size.height), display: true)
        invalidateShadow()
    }

    override var canBecomeKey: Bool { true }

    /// Escape.
    override func cancelOperation(_ sender: Any?) { onClose() }

    override func sendEvent(_ event: NSEvent) {
        if [.keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel, .mouseMoved].contains(event.type) {
            lastUsed = ProcessInfo.processInfo.systemUptime
        }
        super.sendEvent(event)
    }
}
