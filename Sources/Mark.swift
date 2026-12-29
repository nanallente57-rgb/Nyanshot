import AppKit
import CoreImage

enum Tool: String, CaseIterable, Identifiable {
    case pick, crop, box, oval, arrow, line, text, mosaic, number, pen, marker
    var id: String { rawValue }
    var name: String { T("tool.\(rawValue)") }
    var symbol: String {
        switch self {
        case .pick: "cursorarrow"; case .crop: "crop"; case .box: "rectangle"; case .oval: "circle"; case .arrow: "arrow.up.right"; case .line: "line.diagonal"
        case .text: "textformat"; case .mosaic: "checkerboard.rectangle"; case .number: "1.circle"; case .pen: "scribble"; case .marker: "highlighter"
        }
    }
    /// 和 CleanShot 的標註視窗一樣；F＝實心方框
    var key: String {
        switch self { case .pick: "v"; case .crop: "k"; case .box: "r"; case .oval: "e"; case .arrow: "a"; case .line: "l"; case .text: "t"; case .mosaic: "p"; case .number: "c"; case .pen: "d"; case .marker: "m" }
    }
    var fills: Bool { self == .box || self == .oval || self == .text }
}

/// 一個標註。座標是圖上的點（左上角起算，1 點＝截圖時的 1 點）。
struct Mark: Identifiable, Equatable {
    var id: UUID
    var tool: Tool, pts: [CGPoint], color: NSColor, size: Int, fill: Bool, text = "", number = 1
    init(_ t: Tool, _ p: [CGPoint], _ c: NSColor, _ s: Int, _ f: Bool) { id = UUID(); tool = t; pts = p; color = c; size = s; fill = f }

    static let colors: [NSColor] = [
        NSColor(srgbRed: 0.957, green: 0.099, blue: 0.202, alpha: 1), NSColor(srgbRed: 1, green: 0.58, blue: 0.1, alpha: 1), NSColor(srgbRed: 1, green: 0.82, blue: 0.1, alpha: 1),
        NSColor(srgbRed: 0.18, green: 0.75, blue: 0.36, alpha: 1), NSColor(srgbRed: 0.1, green: 0.5, blue: 0.98, alpha: 1), NSColor(white: 0.08, alpha: 1), NSColor(white: 1, alpha: 1)]

    var line: CGFloat { [1.5, 2.5, 4, 6, 9][size] }
    var font: NSFont { .systemFont(ofSize: [13, 17, 22, 30, 42][size], weight: .semibold) }
    var dot: CGFloat { [9, 11, 14, 18, 24][size] }            // 編號圓圈的半徑
    private var ink: NSColor { (color.usingColorSpace(.sRGB)?.luma ?? 0) > 0.68 ? NSColor(white: 0.1, alpha: 1) : .white }

    var rect: CGRect {
        guard let a = pts.first else { return .zero }
        switch tool {
        case .text: let z = words.size(); return CGRect(x: a.x, y: a.y, width: max(z.width, 8) + 12, height: max(z.height, font.pointSize) + 6)
        case .number: return CGRect(x: a.x - dot, y: a.y - dot, width: dot * 2, height: dot * 2)
        default: return pts.dropFirst().reduce(CGRect(origin: a, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }
        }
    }
    /// 重畫時要更新的範圍
    var area: CGRect { rect.insetBy(dx: -max(24, line * 5), dy: -max(24, line * 5)) }
    var words: NSAttributedString { NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: fill ? ink : color]) }

    func path() -> CGPath {
        let p = CGMutablePath(), r = rect
        switch tool {
        case .box: p.addRoundedRect(in: r, cornerWidth: min(4, r.width / 2), cornerHeight: min(4, r.height / 2))
        case .oval: p.addEllipse(in: r)
        case .line: p.move(to: pts[0]); p.addLine(to: pts[1])
        case .arrow:   // 尾巴細、往前慢慢變粗的箭頭
            let a = pts[0], b = pts[1], n = max(hypot(b.x - a.x, b.y - a.y), 1), u = CGPoint(x: (b.x - a.x) / n, y: (b.y - a.y) / n), v = CGPoint(x: -u.y, y: u.x)
            let head = min(line * 4.6 + 6, n * 0.9), wide = head * 0.52, neck = line * 0.95, tail = line * 0.35, back = head * 0.82
            let at = { (d: CGFloat, w: CGFloat) in CGPoint(x: b.x - u.x * d + v.x * w, y: b.y - u.y * d + v.y * w) }
            p.addLines(between: [at(n, tail), at(back, neck), at(head, wide), b, at(head, -wide), at(back, -neck), at(n, -tail)]); p.closeSubpath()
        case .pen, .marker:
            guard let f = pts.first else { break }
            p.move(to: f); if pts.count < 3 { p.addLine(to: pts.last!.equalTo(f) ? CGPoint(x: f.x + 0.1, y: f.y) : pts.last!); break }
            for i in 1..<(pts.count - 1) { p.addQuadCurve(to: CGPoint(x: (pts[i].x + pts[i + 1].x) / 2, y: (pts[i].y + pts[i + 1].y) / 2), control: pts[i]) }
            p.addLine(to: pts.last!)
        default: p.addRect(r)
        }
        return p
    }

    /// 畫在左上角為原點的畫布上
    func draw(_ c: CGContext, _ blocks: (CGRect) -> CGImage?) {
        c.saveGState(); defer { c.restoreGState() }
        c.setLineCap(.round); c.setLineJoin(.round); c.setStrokeColor(color.cgColor); c.setFillColor(color.cgColor); c.setLineWidth(line)
        switch tool {
        case .box, .oval: c.addPath(path()); if fill { c.fillPath() } else { c.strokePath() }
        case .line, .pen: c.addPath(path()); c.strokePath()
        case .arrow: c.setLineWidth(line * 0.5); c.addPath(path()); c.drawPath(using: .fillStroke)
        case .marker: c.setBlendMode(.multiply); c.setAlpha(0.5); c.setLineWidth(line * 3 + 8); c.addPath(path()); c.strokePath()
        case .mosaic:
            guard let i = blocks(rect) else { return }
            c.interpolationQuality = .none; c.translateBy(x: rect.minX, y: rect.maxY); c.scaleBy(x: 1, y: -1); c.draw(i, in: CGRect(origin: .zero, size: rect.size))
        case .number:
            c.setShadow(offset: .zero, blur: 3, color: CGColor(gray: 0, alpha: 0.35)); c.fillEllipse(in: rect); c.setShadow(offset: .zero, blur: 0, color: nil)
            put(NSAttributedString(string: "\(number)", attributes: [.font: NSFont.systemFont(ofSize: dot * (number > 9 ? 0.98 : 1.18), weight: .bold), .foregroundColor: ink]), c) { CGPoint(x: rect.midX - $0.width / 2, y: rect.midY - $0.height / 2) }
        case .text:
            if fill { c.addPath(CGPath(roundedRect: rect, cornerWidth: 6, cornerHeight: 6, transform: nil)); c.fillPath() }
            put(words, c) { _ in CGPoint(x: rect.minX + 6, y: rect.minY + 3) }
        case .pick, .crop: break
        }
    }
    private func put(_ s: NSAttributedString, _ c: CGContext, _ at: (CGSize) -> CGPoint) {
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true); s.draw(at: at(s.size())); NSGraphicsContext.restoreGraphicsState()
    }

    func hit(_ p: CGPoint, slack: CGFloat) -> Bool {
        switch tool {
        case .text, .number, .mosaic: return rect.insetBy(dx: -slack / 2, dy: -slack / 2).contains(p)
        case .arrow: return path().contains(p) || path().copy(strokingWithWidth: slack * 2, lineCap: .round, lineJoin: .round, miterLimit: 1).contains(p)
        default:
            if fill, path().contains(p) { return true }
            return path().copy(strokingWithWidth: (tool == .marker ? line * 3 + 8 : line) + slack * 2, lineCap: .round, lineJoin: .round, miterLimit: 1).contains(p)
        }
    }
    mutating func shift(_ d: CGPoint) { pts = pts.map { CGPoint(x: $0.x + d.x, y: $0.y + d.y) } }
    var knobs: [CGPoint] {
        switch tool {
        case .line, .arrow: pts
        case .box, .oval, .mosaic: VeilView.knobs(rect)
        default: []
        }
    }
    mutating func drag(knob i: Int, to p: CGPoint, from r: CGRect) {
        if tool == .line || tool == .arrow { pts[i] = p } else { let q = VeilView.stretch(r, i, to: p); pts = [q.origin, CGPoint(x: q.maxX, y: q.maxY)] }
    }
}

extension NSColor { var luma: CGFloat { 0.299 * redComponent + 0.587 * greenComponent + 0.114 * blueComponent } }

/// 把標註畫進圖裡
enum Baker {
    /// r 是點；回傳很小的一張，放大時不平滑就是馬賽克。格子的顏色另外加一點亂數，沒辦法從格子倒推回原字。
    static func blocks(_ base: CGImage, _ scale: CGFloat, _ r: CGRect, _ size: Int, seed: UUID) -> CGImage? {
        let px = CGRect(x: r.minX * scale, y: r.minY * scale, width: r.width * scale, height: r.height * scale).integral.intersection(CGRect(x: 0, y: 0, width: base.width, height: base.height))
        let cell = [8.0, 10, 13, 18, 26][size] * scale
        guard px.width > 1, px.height > 1, let part = base.cropping(to: px) else { return nil }
        let w = max(1, Int((px.width / cell).rounded(.up))), h = max(1, Int((px.height / cell).rounded(.up)))
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        // 先縮到 4 倍大再縮，平均得乾淨
        if let m = CGContext(data: nil, width: w * 4, height: h * 4, bitsPerComponent: 8, bytesPerRow: 0, space: c.colorSpace!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) {
            m.interpolationQuality = .medium; m.draw(part, in: CGRect(x: 0, y: 0, width: w * 4, height: h * 4)); c.interpolationQuality = .medium
            if let i = m.makeImage() { c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h)) }
        }
        if let d = c.data?.bindMemory(to: UInt8.self, capacity: w * h * 4) {
            var s = UInt64(bitPattern: Int64(seed.uuid.0) << 32 | Int64(seed.uuid.5) << 16 | Int64(seed.uuid.9)) | 1
            for i in 0..<(w * h) { s ^= s << 13; s ^= s >> 7; s ^= s << 17; let n = Int(s % 23) - 11; for k in 0..<3 { d[i * 4 + k] = UInt8(min(255, max(0, Int(d[i * 4 + k]) + n))) } }
        }
        return c.makeImage()
    }

    static func bake(_ base: CGImage, _ scale: CGFloat, _ marks: [Mark], _ crop: CGRect?) -> CGImage {
        let full = CGRect(x: 0, y: 0, width: base.width, height: base.height)
        let px = crop.map { CGRect(x: $0.minX * scale, y: $0.minY * scale, width: $0.width * scale, height: $0.height * scale).integral.intersection(full) } ?? full
        if marks.isEmpty { return px == full ? base : base.cropping(to: px) ?? base }
        let space = base.colorSpace.flatMap { $0.model == .rgb && $0.supportsOutput ? $0 : nil } ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let c = CGContext(data: nil, width: Int(px.width), height: Int(px.height), bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return base }
        c.draw(base, in: CGRect(x: -px.minX, y: px.maxY - full.height, width: full.width, height: full.height))
        c.translateBy(x: 0, y: px.height); c.scaleBy(x: scale, y: -scale); c.translateBy(x: -px.minX / scale, y: -px.minY / scale)
        for m in marks.filter({ $0.tool == .marker }) + marks.filter({ $0.tool != .marker }) { m.draw(c) { blocks(base, scale, $0, m.size, seed: m.id) } }
        return c.makeImage() ?? base
    }
}
