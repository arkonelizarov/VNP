import AppKit

/// The VNP lettering, shared by the app icon, menu bar and panel.
enum Logo {
    /// Outlines of "VNP" in Oswald SemiBold, so the font itself need not be shipped.
    /// Oswald: Copyright 2016 The Oswald Project Authors, SIL Open Font License 1.1.
    private static var letters: CGPath {
        let path = CGMutablePath()
        // V
        path.move(to: CGPoint(x: 175.7, y: 0))
        path.addLine(to: CGPoint(x: 22.2, y: 810))
        path.addLine(to: CGPoint(x: 165.2, y: 810))
        path.addLine(to: CGPoint(x: 260.9, y: 250))
        path.addLine(to: CGPoint(x: 350.7, y: 810))
        path.addLine(to: CGPoint(x: 500.1, y: 810))
        path.addLine(to: CGPoint(x: 345.5, y: 0))
        path.closeSubpath()
        // N
        path.move(to: CGPoint(x: 604.2, y: 0))
        path.addLine(to: CGPoint(x: 604.2, y: 810))
        path.addLine(to: CGPoint(x: 719.7, y: 810))
        path.addLine(to: CGPoint(x: 899.4, y: 388.5))
        path.addLine(to: CGPoint(x: 899.4, y: 810))
        path.addLine(to: CGPoint(x: 1035.9, y: 810))
        path.addLine(to: CGPoint(x: 1035.9, y: 0))
        path.addLine(to: CGPoint(x: 925.3, y: 0))
        path.addLine(to: CGPoint(x: 745, y: 448.3))
        path.addLine(to: CGPoint(x: 745, y: 0))
        path.closeSubpath()
        // P
        path.move(to: CGPoint(x: 1180.1, y: 0))
        path.addLine(to: CGPoint(x: 1180.1, y: 810))
        path.addLine(to: CGPoint(x: 1437, y: 810))
        path.addQuadCurve(to: CGPoint(x: 1556.3, y: 782.7), control: CGPoint(x: 1510, y: 810))
        path.addQuadCurve(to: CGPoint(x: 1624.9, y: 703.5), control: CGPoint(x: 1602.5, y: 755.4))
        path.addQuadCurve(to: CGPoint(x: 1647.3, y: 577.3), control: CGPoint(x: 1647.3, y: 651.5))
        path.addQuadCurve(to: CGPoint(x: 1618.1, y: 440.8), control: CGPoint(x: 1647.3, y: 489.7))
        path.addQuadCurve(to: CGPoint(x: 1537.8, y: 371.4), control: CGPoint(x: 1588.9, y: 391.8))
        path.addQuadCurve(to: CGPoint(x: 1420.7, y: 351), control: CGPoint(x: 1486.7, y: 351))
        path.addLine(to: CGPoint(x: 1345.1, y: 351))
        path.addLine(to: CGPoint(x: 1345.1, y: 0))
        path.closeSubpath()
        path.move(to: CGPoint(x: 1345.1, y: 466.7))
        path.addLine(to: CGPoint(x: 1403.4, y: 466.7))
        path.addQuadCurve(to: CGPoint(x: 1459.1, y: 478.4), control: CGPoint(x: 1439.8, y: 466.7))
        path.addQuadCurve(to: CGPoint(x: 1485.4, y: 515), control: CGPoint(x: 1478.5, y: 490.2))
        path.addQuadCurve(to: CGPoint(x: 1492.3, y: 579.5), control: CGPoint(x: 1492.3, y: 539.7))
        path.addQuadCurve(to: CGPoint(x: 1486.9, y: 641.3), control: CGPoint(x: 1492.3, y: 616.2))
        path.addQuadCurve(to: CGPoint(x: 1462.4, y: 680), control: CGPoint(x: 1481.6, y: 666.4))
        path.addQuadCurve(to: CGPoint(x: 1402.8, y: 693.6), control: CGPoint(x: 1443.3, y: 693.6))
        path.addLine(to: CGPoint(x: 1345.1, y: 693.6))
        path.closeSubpath()
        return path
    }

    /// Fits the lettering into `rect`, centred, in the current context. `condensed` squeezes its width.
    static func drawLetters(in rect: CGRect, color: NSColor, condensed: CGFloat = 1) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let letters = letters
        let box = letters.boundingBoxOfPath
        let scale = min(rect.width / (box.width * condensed), rect.height / box.height)
        context.saveGState()
        context.translateBy(x: rect.midX, y: rect.midY)
        context.scaleBy(x: scale * condensed, y: scale)
        context.translateBy(x: -box.midX, y: -box.midY)
        context.addPath(letters)
        context.setFillColor(color.cgColor)
        context.fillPath()
        context.restoreGState()
    }

    /// Outlined badge when disconnected, solid badge with cut-out letters when connected.
    /// A template image, so macOS tints it for light and dark menu bars.
    static func menuBarImage(connected: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 21, height: 14), flipped: false) { bounds in
            let badge = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 3.5, yRadius: 3.5)
            NSColor.black.set()
            badge.lineWidth = 1
            badge.stroke()
            if connected {
                badge.fill()
                NSGraphicsContext.current?.cgContext.setBlendMode(.destinationOut)
            }
            drawLetters(in: bounds.insetBy(dx: 3, dy: 3), color: .black, condensed: 0.88)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = connected ? "VNP: connected" : "VNP: disconnected"
        return image
    }

    /// App icon on Apple's 1024 grid (824 pt body).
    static func drawAppIcon(in bounds: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let unit = bounds.width / 1024
        let body = bounds.insetBy(dx: 100 * unit, dy: 100 * unit)
        let shape = NSBezierPath(roundedRect: body, xRadius: 185 * unit, yRadius: 185 * unit)

        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -10 * unit), blur: 24 * unit, color: NSColor.black.withAlphaComponent(0.3).cgColor)
        NSColor(srgbRed: 0.04, green: 0.30, blue: 0.42, alpha: 1).set()
        shape.fill()
        context.restoreGState()

        NSGradient(colors: [
            NSColor(srgbRed: 0.16, green: 0.83, blue: 0.67, alpha: 1),
            NSColor(srgbRed: 0.03, green: 0.52, blue: 0.62, alpha: 1),
            NSColor(srgbRed: 0.03, green: 0.24, blue: 0.40, alpha: 1),
        ])?.draw(in: shape, angle: -65)

        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -8 * unit), blur: 18 * unit, color: NSColor.black.withAlphaComponent(0.25).cgColor)
        drawLetters(in: body.insetBy(dx: 120 * unit, dy: 200 * unit), color: .white)
        context.restoreGState()
    }
}
