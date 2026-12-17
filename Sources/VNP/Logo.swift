import AppKit

/// The VNP lettering, shared by the app icon, menu bar and panel.
enum Logo {
    /// Outlines of "vnp" in Merchant Black, the typeface of superdone.co, so the font itself is not shipped.
    private static var letters: CGPath {
        let path = CGMutablePath()
        // v
        path.move(to: CGPoint(x: 216, y: 516))
        path.addQuadCurve(to: CGPoint(x: 186, y: 498), control: CGPoint(x: 189, y: 516))
        path.addQuadCurve(to: CGPoint(x: 195, y: 455), control: CGPoint(x: 183, y: 480))
        path.addLine(to: CGPoint(x: 323, y: 181))
        path.addLine(to: CGPoint(x: 451, y: 454))
        path.addQuadCurve(to: CGPoint(x: 463, y: 498), control: CGPoint(x: 463, y: 480))
        path.addQuadCurve(to: CGPoint(x: 438, y: 516), control: CGPoint(x: 463, y: 516))
        path.addLine(to: CGPoint(x: 438, y: 522))
        path.addLine(to: CGPoint(x: 526, y: 522))
        path.addLine(to: CGPoint(x: 526, y: 516))
        path.addQuadCurve(to: CGPoint(x: 500.5, y: 497), control: CGPoint(x: 512, y: 516))
        path.addQuadCurve(to: CGPoint(x: 476, y: 450), control: CGPoint(x: 489, y: 478))
        path.addLine(to: CGPoint(x: 262, y: -6))
        path.addLine(to: CGPoint(x: 228, y: -6))
        path.addLine(to: CGPoint(x: 11, y: 455))
        path.addQuadCurve(to: CGPoint(x: -14, y: 500), control: CGPoint(x: -3, y: 484))
        path.addQuadCurve(to: CGPoint(x: -45, y: 516), control: CGPoint(x: -25, y: 516))
        path.addLine(to: CGPoint(x: -45, y: 522))
        path.addLine(to: CGPoint(x: 216, y: 522))
        path.closeSubpath()
        // n
        path.move(to: CGPoint(x: 560, y: 462))
        path.addQuadCurve(to: CGPoint(x: 553, y: 505), control: CGPoint(x: 560, y: 494))
        path.addQuadCurve(to: CGPoint(x: 529, y: 516), control: CGPoint(x: 546, y: 516))
        path.addLine(to: CGPoint(x: 529, y: 522))
        path.addLine(to: CGPoint(x: 727, y: 522))
        path.addLine(to: CGPoint(x: 727, y: 350))
        path.addQuadCurve(to: CGPoint(x: 765.5, y: 424), control: CGPoint(x: 742, y: 391))
        path.addQuadCurve(to: CGPoint(x: 817, y: 480), control: CGPoint(x: 789, y: 457))
        path.addQuadCurve(to: CGPoint(x: 875, y: 515.5), control: CGPoint(x: 845, y: 503))
        path.addQuadCurve(to: CGPoint(x: 934, y: 528), control: CGPoint(x: 905, y: 528))
        path.addQuadCurve(to: CGPoint(x: 987, y: 516), control: CGPoint(x: 962, y: 528))
        path.addQuadCurve(to: CGPoint(x: 1031, y: 478.5), control: CGPoint(x: 1012, y: 504))
        path.addQuadCurve(to: CGPoint(x: 1061, y: 413.5), control: CGPoint(x: 1050, y: 453))
        path.addQuadCurve(to: CGPoint(x: 1072, y: 319), control: CGPoint(x: 1072, y: 374))
        path.addLine(to: CGPoint(x: 1072, y: 60))
        path.addQuadCurve(to: CGPoint(x: 1079, y: 17), control: CGPoint(x: 1072, y: 28))
        path.addQuadCurve(to: CGPoint(x: 1103, y: 6), control: CGPoint(x: 1086, y: 6))
        path.addLine(to: CGPoint(x: 1103, y: 0))
        path.addLine(to: CGPoint(x: 861, y: 0))
        path.addLine(to: CGPoint(x: 861, y: 6))
        path.addQuadCurve(to: CGPoint(x: 885, y: 16.5), control: CGPoint(x: 878, y: 6))
        path.addQuadCurve(to: CGPoint(x: 892, y: 56), control: CGPoint(x: 892, y: 27))
        path.addLine(to: CGPoint(x: 892, y: 310))
        path.addQuadCurve(to: CGPoint(x: 888, y: 372), control: CGPoint(x: 892, y: 347))
        path.addQuadCurve(to: CGPoint(x: 877, y: 412.5), control: CGPoint(x: 884, y: 397))
        path.addQuadCurve(to: CGPoint(x: 860, y: 435), control: CGPoint(x: 870, y: 428))
        path.addQuadCurve(to: CGPoint(x: 839, y: 442), control: CGPoint(x: 850, y: 442))
        path.addQuadCurve(to: CGPoint(x: 809, y: 431), control: CGPoint(x: 825, y: 442))
        path.addQuadCurve(to: CGPoint(x: 779, y: 402), control: CGPoint(x: 793, y: 420))
        path.addQuadCurve(to: CGPoint(x: 753, y: 360), control: CGPoint(x: 765, y: 384))
        path.addQuadCurve(to: CGPoint(x: 735, y: 309), control: CGPoint(x: 741, y: 336))
        path.addLine(to: CGPoint(x: 735, y: 60))
        path.addQuadCurve(to: CGPoint(x: 742, y: 17), control: CGPoint(x: 735, y: 28))
        path.addQuadCurve(to: CGPoint(x: 766, y: 6), control: CGPoint(x: 749, y: 6))
        path.addLine(to: CGPoint(x: 766, y: 0))
        path.addLine(to: CGPoint(x: 529, y: 0))
        path.addLine(to: CGPoint(x: 529, y: 6))
        path.addQuadCurve(to: CGPoint(x: 553, y: 17), control: CGPoint(x: 546, y: 6))
        path.addQuadCurve(to: CGPoint(x: 560, y: 60), control: CGPoint(x: 560, y: 28))
        path.closeSubpath()
        // p
        path.move(to: CGPoint(x: 1160, y: 462))
        path.addQuadCurve(to: CGPoint(x: 1156, y: 504), control: CGPoint(x: 1160, y: 492))
        path.addQuadCurve(to: CGPoint(x: 1129, y: 516), control: CGPoint(x: 1152, y: 516))
        path.addLine(to: CGPoint(x: 1129, y: 522))
        path.addLine(to: CGPoint(x: 1327, y: 522))
        path.addLine(to: CGPoint(x: 1327, y: 390))
        path.addQuadCurve(to: CGPoint(x: 1395.5, y: 493.5), control: CGPoint(x: 1351, y: 459))
        path.addQuadCurve(to: CGPoint(x: 1501, y: 528), control: CGPoint(x: 1440, y: 528))
        path.addQuadCurve(to: CGPoint(x: 1584, y: 509), control: CGPoint(x: 1546, y: 528))
        path.addQuadCurve(to: CGPoint(x: 1649.5, y: 455), control: CGPoint(x: 1622, y: 490))
        path.addQuadCurve(to: CGPoint(x: 1692.5, y: 372), control: CGPoint(x: 1677, y: 420))
        path.addQuadCurve(to: CGPoint(x: 1708, y: 265), control: CGPoint(x: 1708, y: 324))
        path.addQuadCurve(to: CGPoint(x: 1692, y: 156), control: CGPoint(x: 1708, y: 206))
        path.addQuadCurve(to: CGPoint(x: 1648, y: 70), control: CGPoint(x: 1676, y: 106))
        path.addQuadCurve(to: CGPoint(x: 1582, y: 14), control: CGPoint(x: 1620, y: 34))
        path.addQuadCurve(to: CGPoint(x: 1499, y: -6), control: CGPoint(x: 1544, y: -6))
        path.addQuadCurve(to: CGPoint(x: 1403, y: 24.5), control: CGPoint(x: 1445, y: -6))
        path.addQuadCurve(to: CGPoint(x: 1335, y: 113), control: CGPoint(x: 1361, y: 55))
        path.addLine(to: CGPoint(x: 1335, y: -138))
        path.addQuadCurve(to: CGPoint(x: 1341.5, y: -180), control: CGPoint(x: 1335, y: -168))
        path.addQuadCurve(to: CGPoint(x: 1366, y: -192), control: CGPoint(x: 1348, y: -192))
        path.addLine(to: CGPoint(x: 1366, y: -198))
        path.addLine(to: CGPoint(x: 1129, y: -198))
        path.addLine(to: CGPoint(x: 1129, y: -192))
        path.addQuadCurve(to: CGPoint(x: 1153.5, y: -180), control: CGPoint(x: 1147, y: -192))
        path.addQuadCurve(to: CGPoint(x: 1160, y: -138), control: CGPoint(x: 1160, y: -168))
        path.closeSubpath()
        path.move(to: CGPoint(x: 1335, y: 170))
        path.addQuadCurve(to: CGPoint(x: 1373.5, y: 89), control: CGPoint(x: 1348, y: 118))
        path.addQuadCurve(to: CGPoint(x: 1431, y: 60), control: CGPoint(x: 1399, y: 60))
        path.addQuadCurve(to: CGPoint(x: 1502, y: 113), control: CGPoint(x: 1476, y: 60))
        path.addQuadCurve(to: CGPoint(x: 1528, y: 263), control: CGPoint(x: 1528, y: 166))
        path.addQuadCurve(to: CGPoint(x: 1502.5, y: 410), control: CGPoint(x: 1528, y: 358))
        path.addQuadCurve(to: CGPoint(x: 1432, y: 462), control: CGPoint(x: 1477, y: 462))
        path.addQuadCurve(to: CGPoint(x: 1373, y: 433), control: CGPoint(x: 1398, y: 462))
        path.addQuadCurve(to: CGPoint(x: 1335, y: 351), control: CGPoint(x: 1348, y: 404))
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
        // Centred by eye, not by the outline: the line of letters sits in the middle with the tail of
        // the "p" hanging below, and the word moves left because "np" is much heavier than "v".
        context.translateBy(x: -(box.midX + box.width * 0.016), y: -box.maxY / 2)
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
            drawLetters(in: bounds.insetBy(dx: 2.5, dy: 2.5), color: .black, condensed: 0.92)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = connected ? "VNP: connected" : "VNP: disconnected"
        return image
    }

    /// App icon on Apple's 1024 grid (824 pt body).
    static func drawAppIcon(in bounds: CGRect) {
        let unit = bounds.width / 1024
        let body = bounds.insetBy(dx: 100 * unit, dy: 100 * unit)
        let shape = NSBezierPath(roundedRect: body, xRadius: 185 * unit, yRadius: 185 * unit)

        // One flat colour with black lettering, like superdone.co.
        NSColor(srgbRed: 208 / 255, green: 1, blue: 0, alpha: 1).set()
        shape.fill()
        drawLetters(in: body.insetBy(dx: 122 * unit, dy: 200 * unit), color: .black)
    }
}
