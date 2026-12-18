import AppKit

/// The VNP logo: a switch whose knob is a face. Asleep when off, awake while connecting, smiling when on.
/// Shared by the app icon and the menu bar.
enum Logo {
    /// Where the knob rests. Everything in between is drawn too, so the logo can move smoothly.
    static let off: CGFloat = 0, connecting: CGFloat = 0.5, on: CGFloat = 1

    /// The switch is drawn on this grid and scaled to fit.
    private static let grid = CGSize(width: 88, height: 52)

    /// Fits the switch into `rect`, centred, in the current context. The gaps are see-through.
    static func draw(_ position: CGFloat, in rect: CGRect, color: NSColor) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let scale = min(rect.width / grid.width, rect.height / grid.height)
        context.saveGState()
        context.translateBy(x: rect.midX - grid.width * scale / 2, y: rect.midY - grid.height * scale / 2)
        context.scaleBy(x: scale, y: scale)
        // A layer, so that cutting out the face does not cut through what is behind the logo.
        context.beginTransparencyLayer(auxiliaryInfo: nil)

        let p = min(max(position, 0), 1)
        let awake = ramp(p, 0.05, 0.4)      // the eyes open
        let filled = ramp(p, 0.45, 1)       // the opening shrinks until it is the face itself
        let light = ramp(p, 0.55, 0.85)     // the face turns from dark to light, which looks like a blink
        let smile = ramp(p, 0.7, 1)

        // The body, with an opening that shrinks from the whole switch to a round face on the right.
        let body = CGRect(origin: .zero, size: grid)
        let opening = CGRect(x: 5 + 37 * filled, y: 5 + filled, width: 78 - 38 * filled, height: 42 - 2 * filled)
        context.setFillColor(color.cgColor)
        context.addPath(pill(body))
        context.fillPath()
        context.setBlendMode(.clear)
        context.addPath(pill(opening))
        context.fillPath()

        // The dark knob fades into the opening, and its face changes shade with it.
        let knob = CGPoint(x: 26 + 36 * p, y: 26)
        context.setBlendMode(.copy)
        context.setFillColor(color.withAlphaComponent(1 - light).cgColor)
        context.addPath(pill(CGRect(center: knob, width: 34, height: 34)))
        context.fillPath()

        let face = color.withAlphaComponent(light).cgColor
        context.setFillColor(face)
        let eye = CGSize(width: 11 - 3.8 * awake, height: 4 + 3.2 * awake)
        for side: CGFloat in [-1, 1] {
            let centre = CGPoint(x: knob.x + side * (6.5 + 0.5 * light), y: 25 + 2 * awake + 4 * light)
            context.addPath(pill(CGRect(center: centre, width: eye.width, height: eye.height)))
            context.fillPath()
        }
        if smile > 0 {
            let half = 4 + 4.5 * smile
            context.setStrokeColor(face)
            context.setLineCap(.round)
            context.setLineWidth(4.4 * smile)
            context.move(to: CGPoint(x: knob.x - half, y: 22))
            context.addQuadCurve(to: CGPoint(x: knob.x + half, y: 22), control: CGPoint(x: knob.x, y: 22 - 10 * smile))
            context.strokePath()
        }
        context.endTransparencyLayer()
        context.restoreGState()
    }

    private static func pill(_ rect: CGRect) -> CGPath {
        let radius = min(rect.width, rect.height) / 2
        return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }

    /// Goes smoothly from 0 to 1 while `value` goes from `start` to `end`.
    private static func ramp(_ value: CGFloat, _ start: CGFloat, _ end: CGFloat) -> CGFloat {
        let t = min(max((value - start) / (end - start), 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// A template image, so macOS tints it for light and dark menu bars.
    static func menuBarImage(_ position: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: 24, height: 14), flipped: false) { bounds in
            draw(position, in: bounds, color: .black)
            return true
        }
        image.isTemplate = true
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
        draw(on, in: body.insetBy(dx: 122 * unit, dy: 122 * unit), color: .black)
    }
}

private extension CGRect {
    init(center: CGPoint, width: CGFloat, height: CGFloat) {
        self.init(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
    }
}
