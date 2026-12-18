import AppKit

/// The VNP logo: a switch whose knob is a face. Asleep when off, awake while connecting, smiling when on.
/// Shared by the app icon and the menu bar.
enum Logo {
    enum State { case off, connecting, on }

    /// The switch is drawn on this grid and scaled to fit.
    private static let grid = CGSize(width: 88, height: 52)

    /// Fits the switch into `rect`, centred, in the current context. The gaps are see-through.
    static func draw(_ state: State, in rect: CGRect, color: NSColor) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let scale = min(rect.width / grid.width, rect.height / grid.height)
        context.saveGState()
        context.translateBy(x: rect.midX - grid.width * scale / 2, y: rect.midY - grid.height * scale / 2)
        context.scaleBy(x: scale, y: scale)
        // A layer, so that cutting out the face does not cut through what is behind the logo.
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setFillColor(color.cgColor)
        context.setStrokeColor(color.cgColor)
        context.setLineCap(.round)

        let body = CGRect(origin: .zero, size: grid)
        func pill(_ rect: CGRect) -> CGPath {
            CGPath(roundedRect: rect, cornerWidth: rect.height / 2, cornerHeight: rect.height / 2, transform: nil)
        }
        func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
            context.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
        }

        if state == .on {
            context.addPath(pill(body))
            context.fillPath()
            context.setBlendMode(.clear)
            dot(62, 26, 20)
            context.setBlendMode(.normal)
            dot(55, 31, 3.6)
            dot(69, 31, 3.6)
            context.setLineWidth(4.4)
            context.move(to: CGPoint(x: 53.5, y: 22))
            context.addQuadCurve(to: CGPoint(x: 70.5, y: 22), control: CGPoint(x: 62, y: 12))
            context.strokePath()
        } else {
            context.setLineWidth(5)
            context.addPath(pill(body.insetBy(dx: 2.5, dy: 2.5)))
            context.strokePath()
            let x: CGFloat = state == .off ? 26 : 44
            dot(x, 26, 17)
            context.setBlendMode(.clear)
            if state == .off {
                context.setLineWidth(4)
                for left in [x - 10, x + 3] {
                    context.move(to: CGPoint(x: left, y: 25))
                    context.addLine(to: CGPoint(x: left + 7, y: 25))
                }
                context.strokePath()
            } else {
                dot(x - 6.5, 27, 3.6)
                dot(x + 6.5, 27, 3.6)
            }
        }
        context.endTransparencyLayer()
        context.restoreGState()
    }

    /// A template image, so macOS tints it for light and dark menu bars.
    static func menuBarImage(_ state: State) -> NSImage {
        let image = NSImage(size: NSSize(width: 24, height: 14), flipped: false) { bounds in
            draw(state, in: bounds, color: .black)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = switch state {
        case .off: "VNP: disconnected"
        case .connecting: "VNP: connecting"
        case .on: "VNP: connected"
        }
        return image
    }

    /// App icon on Apple's 1024 grid (824 pt body).
    static func drawAppIcon(in bounds: CGRect) {
        let unit = bounds.width / 1024
        let body = bounds.insetBy(dx: 100 * unit, dy: 100 * unit)
        let shape = NSBezierPath(roundedRect: body, xRadius: 185 * unit, yRadius: 185 * unit)

        // One flat colour with a black logo, like superdone.co.
        NSColor(srgbRed: 208 / 255, green: 1, blue: 0, alpha: 1).set()
        shape.fill()
        draw(.on, in: body.insetBy(dx: 122 * unit, dy: 122 * unit), color: .black)
    }
}
