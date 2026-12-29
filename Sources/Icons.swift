import AppKit

/// 選單用的圖示，自己畫的：24 點的格子、圖案約 16 點、線頭和轉角都是圓的。格子大，選單每列才不會擠
enum Icons {
    enum Name: CaseIterable { case all, area, last, screen, window, scroll, timer, record, hide, show, open, paste, pin, reopen, note }

    static func menu(_ n: Name) -> NSImage {
        let i = NSImage(size: NSSize(width: 24, height: 24), flipped: true) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.setLineCap(.round); c.setLineJoin(.round); c.setLineWidth(1.7); c.setStrokeColor(.black); c.setFillColor(.black); draw(n, c); return true
        }
        i.isTemplate = true; return i
    }

    private static func draw(_ n: Name, _ c: CGContext) {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        func line(_ q: CGPoint...) { c.addLines(between: q); c.strokePath() }
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath { CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil) }
        func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat = 1) { c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
        func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a: CGFloat, _ b: CGFloat) { c.addArc(center: p(x, y), radius: r, startAngle: a * .pi / 180, endAngle: b * .pi / 180, clockwise: false); c.strokePath() }   // 角度順時針，0 在右邊
        switch n {
        case .all:
            c.strokeEllipse(in: CGRect(x: 4.4, y: 4.4, width: 15.2, height: 15.2)); line(p(10.7, 9.9), p(12.4, 8.7), p(12.4, 15.3))
        case .area:
            for (sx, sy) in [(CGFloat(1), CGFloat(1)), (-1, 1), (-1, -1), (1, -1)] {
                c.saveGState(); c.translateBy(x: 12, y: 12); c.scaleBy(x: sx, y: sy); c.move(to: p(-7.4, -3.2)); c.addLine(to: p(-7.4, -4)); c.addArc(tangent1End: p(-7.4, -7.4), tangent2End: p(-3.2, -7.4), radius: 3.6); c.addLine(to: p(-3.2, -7.4)); c.strokePath(); c.restoreGState()
            }
        case .last:
            ring(12, 12.4, 7.2, 95, 285); line(p(11.4, 2.9), p(14.4, 5.3), p(11.9, 8.2)); for a in [CGFloat(-38), -8, 22, 52] { dot(12 + 7.2 * cos(a * .pi / 180), 12.4 + 7.2 * sin(a * .pi / 180), 0.95) }
        case .screen:
            c.addPath(box(4, 5, 16, 11, 3)); c.strokePath(); line(p(12, 16), p(12, 19)); line(p(8.8, 19.2), p(15.2, 19.2))
        case .window:
            c.addPath(box(4, 5.2, 16, 13.6, 3.6)); c.strokePath(); for x in [CGFloat(7.4), 10, 12.6] { dot(x, 8.5, 0.85) }
        case .scroll:
            dot(12, 4.9, 1.05); line(p(12, 8.4), p(12, 19)); line(p(7.6, 14.8), p(12, 19.2), p(16.4, 14.8))
        case .timer:
            ring(12, 12.6, 7.2, -90, 222); line(p(12, 5.4), p(12, 8.2)); line(p(12, 12.8), p(8.9, 10.4))
        case .record:
            c.addPath(box(3.4, 6.8, 11.6, 10.4, 3.2)); c.strokePath(); line(p(17.4, 11), p(20.6, 8.8), p(20.6, 15.2), p(17.4, 13), p(17.4, 11))
        case .show, .hide:
            c.move(to: p(3.6, 12)); c.addCurve(to: p(20.4, 12), control1: p(7.2, 4.8), control2: p(16.8, 4.8)); c.addCurve(to: p(3.6, 12), control1: p(16.8, 19.2), control2: p(7.2, 19.2)); c.closePath(); c.strokePath(); dot(12, 12, 2.5)
            if n == .hide { c.setBlendMode(.clear); c.setLineWidth(5); line(p(5.6, 18.8), p(18.4, 5.2)); c.setBlendMode(.normal); c.setLineWidth(1.7); line(p(5.6, 18.8), p(18.4, 5.2)) }
        case .open:
            c.move(to: p(4.8, 19.2)); c.addLine(to: p(5.8, 14.8)); c.addLine(to: p(14.6, 6)); c.addCurve(to: p(18, 9.4), control1: p(16.9, 3.7), control2: p(20.3, 7.1)); c.addLine(to: p(9.2, 18.2)); c.closePath(); c.strokePath(); line(p(12.7, 7.9), p(16.1, 11.3))
        case .paste:
            c.addPath(box(8.6, 8.4, 11, 11.4, 3.2)); c.strokePath(); c.move(to: p(5.6, 15.4)); c.addArc(tangent1End: p(4.4, 15.4), tangent2End: p(4.4, 12), radius: 1.2); c.addLine(to: p(4.4, 7.4)); c.addArc(tangent1End: p(4.4, 4.2), tangent2End: p(8, 4.2), radius: 3.2); c.addLine(to: p(12, 4.2)); c.addArc(tangent1End: p(15.2, 4.2), tangent2End: p(15.2, 5.4), radius: 1.2); c.strokePath()
        case .pin:
            c.translateBy(x: 12, y: 12); c.rotate(by: .pi / 4.5); c.translateBy(x: -12, y: -12.4)
            c.move(to: p(9.4, 4.4)); c.addLine(to: p(14.6, 4.4)); c.addLine(to: p(14.6, 9.6)); c.addCurve(to: p(16.8, 13.4), control1: p(14.6, 11.2), control2: p(16.8, 11.4)); c.addLine(to: p(7.2, 13.4)); c.addCurve(to: p(9.4, 9.6), control1: p(7.2, 11.4), control2: p(9.4, 11.2)); c.closePath(); c.strokePath(); line(p(12, 13.4), p(12, 20))
        case .note:   // 有耳朵的便利貼
            c.addPath(Note.loop([(4, 19.4, 3.4), (4, 9.4, 1.6), (4.9, 3.6, 1.3), (8.4, 7, 0.8), (11, 7, 0.8), (14.5, 3.6, 1.3), (15.4, 8.4, 1), (20, 8.4, 3), (20, 19.4, 3.4)])); c.strokePath(); line(p(8, 13), p(15.8, 13)); line(p(8, 16), p(12.4, 16))
        case .reopen:
            ring(12.6, 12, 7.2, 205, 505); line(p(3.3, 6), p(5.7, 9.4), p(9.4, 7.7)); line(p(12.6, 8.2), p(12.6, 12.3), p(15.4, 13.9))
        }
    }
}
