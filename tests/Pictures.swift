import AppKit
import ScreenCaptureKit
import SwiftUI

/// README 的圖。NYANSHOT_TEST=pictures；便利貼、選取框、控制列、標註視窗都是 App 自己畫的，後面的桌面是這裡畫的。全部不放上螢幕。
@MainActor enum Pictures {
    typealias R = CGRect
    static let out = SelfTest.out.appending(path: "pictures")
    nonisolated static func c(_ h: Int, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a) }
    static let wall = 0xF4D5CB, line = 0xE4E4E8
    static func say(_ tw: String, _ cn: String, _ en: String, _ ja: String) -> String { [.tw: tw, .cn: cn, .en: en, .ja: ja][Words.now] ?? en }

    // MARK: 畫圖的工具（左上角為原點）

    static func pic(_ w: CGFloat, _ h: CGFloat, _ s: CGFloat = 2, _ f: (CGContext) -> Void) -> CGImage {
        let g = CGContext(data: nil, width: Int((w * s).rounded()), height: Int((h * s).rounded()), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        g.translateBy(x: 0, y: h * s); g.scaleBy(x: s, y: -s); g.interpolationQuality = .high
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: true); f(g); NSGraphicsContext.restoreGraphicsState(); return g.makeImage()!
    }
    nonisolated static func box(_ g: CGContext, _ r: R, _ k: CGFloat, _ f: CGColor) { g.setFillColor(f); g.addPath(CGPath(roundedRect: r, cornerWidth: min(k, r.width / 2, r.height / 2), cornerHeight: min(k, r.width / 2, r.height / 2), transform: nil)); g.fillPath() }
    static func image(_ g: CGContext, _ i: CGImage, _ r: R, round k: CGFloat = 0, shadow: Bool = false, _ a: CGFloat = 1) {
        g.saveGState(); defer { g.restoreGState() }; g.setAlpha(a)
        if shadow { g.setShadow(offset: CGSize(width: 0, height: -5), blur: 18, color: c(0x3A2A30, 0.3)) }
        if k > 0 { g.addPath(CGPath(roundedRect: r, cornerWidth: k, cornerHeight: k, transform: nil)); g.clip() }
        g.translateBy(x: r.minX, y: r.maxY); g.scaleBy(x: 1, y: -1); g.draw(i, in: R(origin: .zero, size: r.size))
    }
    nonisolated static func text(_ s: String, _ p: CGPoint, _ z: CGFloat, _ w: NSFont.Weight = .regular, _ k: Int = 0x2B2C33, wide: CGFloat = 1000, draw: Bool = true) -> CGSize {
        let a = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: z, weight: w), .foregroundColor: NSColor(cgColor: c(k))!]), b = a.boundingRect(with: CGSize(width: wide, height: 900), options: [.usesLineFragmentOrigin, .usesFontLeading])
        if draw { a.draw(with: R(x: p.x, y: p.y, width: b.width.rounded(.up) + 1, height: b.height.rounded(.up)), options: [.usesLineFragmentOrigin, .usesFontLeading]) }; return CGSize(width: b.width.rounded(.up) + 1, height: b.height.rounded(.up))
    }
    static func window(_ g: CGContext, _ r: R, bar: Bool = true) {
        g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: -6), blur: 22, color: c(0x3A2A30, 0.22)); box(g, r, 12, c(0xFFFFFF)); g.restoreGState()
        for (i, k) in [0xF3A49B, 0xF6D08B, 0xA9D9AC].enumerated() { box(g, R(x: r.minX + 14 + CGFloat(i) * 16, y: r.minY + 13, width: 9, height: 9), 5, c(k)) }
        if bar { box(g, R(x: r.minX + 76, y: r.minY + 9, width: r.width - 96, height: 17), 8, c(0xF1F1F4)) }
    }
    static func lines(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ n: Int, gap: CGFloat = 15) { for i in 0..<n { box(g, R(x: x, y: y + CGFloat(i) * gap, width: w * [1, 0.92, 0.97, 0.6, 0.95, 0.88, 0.45][i % 7], height: 6), 3, c(line)) } }
    /// App 的畫面，2 倍
    static func shot(_ v: NSView, _ s: CGFloat = 2) -> CGImage {
        v.layoutSubtreeIfNeeded(); v.displayIfNeeded(); let b = v.bounds.size
        let g = CGContext(data: nil, width: Int((b.width * s).rounded()), height: Int((b.height * s).rounded()), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        if v.layer!.isGeometryFlipped { g.translateBy(x: 0, y: b.height * s); g.scaleBy(x: s, y: -s) } else { g.scaleBy(x: s, y: s) }; CATransaction.flush(); v.layer!.render(in: g); return g.makeImage()!
    }
    static func write(_ i: CGImage, _ n: String, _ s: CGFloat = 2) { let u = out.appending(path: n + ".png"); try? FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); Pic.write(i, scale: s, to: u) }
    static func cursor(_ g: CGContext, _ p: CGPoint) {
        let q = CGMutablePath(); q.addLines(between: [(0, 0), (0, 16.5), (3.9, 13), (6.4, 18.8), (8.8, 17.8), (6.3, 12.1), (11.5, 12.1)].map { CGPoint(x: p.x + $0.0, y: p.y + $0.1) }); q.closeSubpath()
        g.setLineJoin(.round); g.addPath(q); g.setStrokeColor(.white); g.setLineWidth(2.6); g.strokePath(); g.addPath(q); g.setFillColor(c(0x15151A)); g.fillPath()
    }
    static func cross(_ g: CGContext, _ p: CGPoint) {
        for (w, k) in [(CGFloat(3), CGColor(gray: 1, alpha: 0.9)), (1.2, c(0x15151A))] { g.setLineWidth(w); g.setStrokeColor(k); g.move(to: CGPoint(x: p.x - 9, y: p.y)); g.addLine(to: CGPoint(x: p.x + 9, y: p.y)); g.move(to: CGPoint(x: p.x, y: p.y - 9)); g.addLine(to: CGPoint(x: p.x, y: p.y + 9)); g.strokePath() }
    }

    // MARK: 被截的東西

    static func fade(_ g: CGContext, _ r: R, _ k: [Int]) { g.saveGState(); g.clip(to: r); g.drawLinearGradient(CGGradient(colorsSpace: nil, colors: k.map { c($0) } as CFArray, locations: nil)!, start: CGPoint(x: 0, y: r.minY), end: CGPoint(x: 0, y: r.maxY), options: []); g.restoreGState() }
    /// 海邊黃昏，牆上坐著一隻貓
    static func sea(_ w: CGFloat, _ h: CGFloat) -> CGImage { pic(w, h) { g in
        let y = h * 0.6; fade(g, R(x: 0, y: 0, width: w, height: y), [0x8FA9D6, 0xF3B9A6, 0xFFDDA6]); box(g, R(x: w * 0.62 - h * 0.13, y: y - h * 0.2, width: h * 0.26, height: h * 0.26), h, c(0xFFF3D0))
        fade(g, R(x: 0, y: y, width: w, height: h - y), [0xE7A896, 0x6F86B4])
        for i in 0..<5 { let k = CGFloat(i), z = h * (0.2 - k * 0.022); box(g, R(x: w * 0.62 - z / 2, y: y + 5 + k * h * 0.055, width: z, height: 2.4), 2, c(0xFFF3D0, 0.75)) }
        let m = CGMutablePath(); m.move(to: CGPoint(x: 0, y: y)); m.addCurve(to: CGPoint(x: w * 0.42, y: y), control1: CGPoint(x: w * 0.1, y: y - h * 0.26), control2: CGPoint(x: w * 0.24, y: y - h * 0.16)); m.closeSubpath(); g.addPath(m); g.setFillColor(c(0x7D7FA8)); g.fillPath()
        let q = h * 0.86, x = w * 0.2, u = h * 0.0088; box(g, R(x: -4, y: q, width: w + 8, height: h), 0, c(0x4A4763))
        func pt(_ a: CGFloat, _ b: CGFloat) -> CGPoint { CGPoint(x: x + a * u, y: q - b * u) }
        let k = CGMutablePath(); k.move(to: pt(-13, 0)); k.addCurve(to: pt(-6, 26), control1: pt(-15, 14), control2: pt(-8, 18)); k.addLine(to: pt(6, 26)); k.addCurve(to: pt(13, 0), control1: pt(8, 18), control2: pt(15, 14)); k.closeSubpath()
        g.setFillColor(c(0x2E2C44)); g.addPath(k); g.fillPath(); g.fillEllipse(in: R(x: x - 9.5 * u, y: q - 39 * u, width: 19 * u, height: 17 * u)); for s in [CGFloat(-1), 1] { g.addLines(between: [pt(s * 9, 32), pt(s * 8, 44), pt(s * 1.5, 37)]); g.fillPath() }
        let t = CGMutablePath(); t.move(to: pt(11, 2)); t.addCurve(to: pt(24, -7), control1: pt(20, 3), control2: pt(25, 2)); g.addPath(t); g.setStrokeColor(c(0x2E2C44)); g.setLineWidth(4 * u); g.setLineCap(.round); g.strokePath()
    } }
    static func chart(_ w: CGFloat, _ h: CGFloat) -> CGImage { pic(w, h) { g in
        box(g, R(x: 0, y: 0, width: w, height: h), 0, c(0xFFFFFF)); box(g, R(x: 16, y: 14, width: w * 0.36, height: 8), 4, c(0xC9CAD2)); for i in 0..<4 { box(g, R(x: 16, y: h - 18 - CGFloat(i) * (h - 58) / 3.4, width: w - 32, height: 1), 0, c(0xEBEBEF)) }
        let v: [CGFloat] = [0.34, 0.5, 0.42, 0.66, 0.58, 0.95], z = (w - 32) / 6; for (i, k) in v.enumerated() { let y = (h - 58) * k; box(g, R(x: 16 + CGFloat(i) * z + z * 0.2, y: h - 18 - y, width: z * 0.6, height: y), 4, c(i == 5 ? 0xFF7A59 : 0xF9C9B8)) }
    } }
    static func map(_ w: CGFloat, _ h: CGFloat) -> CGImage { pic(w, h) { g in
        box(g, R(x: 0, y: 0, width: w, height: h), 0, c(0xF3EFE6)); box(g, R(x: w * 0.56, y: h * 0.1, width: w * 0.3, height: h * 0.36), 10, c(0xCFE5C4)); box(g, R(x: w * 0.06, y: h * 0.62, width: w * 0.2, height: h * 0.26), 8, c(0xE9E1D3))
        func road(_ k: Int, _ z: CGFloat, _ q: [(CGFloat, CGFloat)]) { g.setStrokeColor(c(k)); g.setLineWidth(z); g.setLineCap(.round); g.setLineJoin(.round); g.addLines(between: q.map { CGPoint(x: $0.0 * w, y: $0.1 * h) }); g.strokePath() }
        g.setStrokeColor(c(0xB9D8EE)); g.setLineWidth(h * 0.12); g.move(to: CGPoint(x: -10, y: h * 0.2)); g.addCurve(to: CGPoint(x: w * 0.4, y: -10), control1: CGPoint(x: w * 0.16, y: h * 0.24), control2: CGPoint(x: w * 0.32, y: h * 0.16)); g.strokePath()
        for (k, z) in [(0xE2DACB, h * 0.052), (0xFFFFFF, h * 0.038)] { road(k, z, [(-0.1, 0.54), (1.1, 0.54)]); road(k, z, [(0.34, -0.1), (0.34, 1.1)]); road(k, z, [(0.92, -0.1), (0.92, 1.1)]); road(k, z, [(0.34, 0.86), (1.1, 0.86)]); road(k, z, [(0.64, 0.54), (0.64, 1.1)]) }
    } }
    static func chat(_ w: CGFloat, _ h: CGFloat) -> CGImage { pic(w, h) { g in
        box(g, R(x: 0, y: 0, width: w, height: h), 0, c(0xF7F8FB)); var y: CGFloat = 14
        for (me, z, n) in [(false, 0.56, 1), (true, 0.44, 1), (false, 0.66, 2), (true, 0.6, 2), (false, 0.36, 1), (true, 0.5, 1)] as [(Bool, CGFloat, Int)] { let t = CGFloat(n) * 11 + 11; guard y + t < h else { break }
            box(g, R(x: me ? w - 14 - w * z : 14, y: y, width: w * z, height: t), 10, c(me ? 0x7FA6DE : 0xE3E5EC)); for i in 0..<n { box(g, R(x: (me ? w - 14 - w * z : 14) + 10, y: y + 8.5 + CGFloat(i) * 11, width: (w * z - 20) * (i == 0 ? 1 : 0.6), height: 5), 3, c(me ? 0xFFFFFF : 0xB9BCC8, me ? 0.8 : 1)) }; y += t + 9 }
    } }
    static func night(_ w: CGFloat, _ h: CGFloat) -> CGImage { pic(w, h) { g in
        fade(g, R(x: 0, y: 0, width: w, height: h), [0x272B49, 0x5C5B8C]); for i in 0..<26 { let k = CGFloat(i); box(g, R(x: (k * 47.3).truncatingRemainder(dividingBy: w), y: (k * 29.9).truncatingRemainder(dividingBy: h * 0.62), width: 1.8, height: 1.8), 1, c(0xFFFFFF, i % 3 == 0 ? 0.9 : 0.5)) }
        box(g, R(x: w * 0.68, y: h * 0.14, width: h * 0.24, height: h * 0.24), h, c(0xFFF0C4)); box(g, R(x: w * 0.68 + h * 0.08, y: h * 0.11, width: h * 0.22, height: h * 0.22), h, c(0x343859))
        for (i, k) in [0.3, 0.44, 0.24, 0.52, 0.36, 0.28, 0.4].enumerated() { let z = w / 7, x = CGFloat(i) * z, t = h * CGFloat(k); box(g, R(x: x, y: h - t, width: z + 1, height: t + 4), 0, c(i % 2 == 0 ? 0x1E2138 : 0x262A45)); for a in 0..<Int(t / 15) { for b in 0..<2 where (a * 3 + b + i) % 3 != 0 { box(g, R(x: x + z * (0.2 + 0.36 * CGFloat(b)), y: h - t + 8 + CGFloat(a) * 15, width: z * 0.22, height: 6), 1, c(0xFFD98A, 0.9)) } } }
    } }
    static func recipe(_ w: CGFloat, _ h: CGFloat) -> CGImage { pic(w, h) { g in
        box(g, R(x: 0, y: 0, width: w, height: h), 0, c(0xFFFDF8)); box(g, R(x: 0, y: 0, width: w, height: h * 0.52), 0, c(0xBFDCD3)); let r = h * 0.2, m = CGPoint(x: w / 2, y: h * 0.27)
        for (k, z) in [(0xFFFFFF, 1.0), (0xF3EDE2, 0.8), (0xF2A65E, 0.62), (0xFFD98A, 0.3)] as [(Int, CGFloat)] { box(g, R(x: m.x - r * z, y: m.y - r * z, width: r * z * 2, height: r * z * 2), r, c(k)) }; box(g, R(x: 14, y: h * 0.58, width: w * 0.42, height: 9), 4, c(0xB7A99A)); lines(g, 14, h * 0.58 + 20, w - 28, 3, gap: 13)
    } }

    // MARK: 貓貓便利貼

    static func item(_ i: CGImage, _ k: Note.Cat) -> Item { let t = Item(image: i, scale: 2); t.home = NSScreen.main!; t.cat = k; return t }
    static func over(_ v: NSView, _ p: CGPoint) { v.mouseEntered(with: NSEvent.enterExitEvent(with: .mouseEntered, location: p, modifierFlags: [], timestamp: 0, windowNumber: v.window!.windowNumber, context: nil, eventNumber: 0, trackingNumber: 0, userData: nil)!) }

    static func cats() async {
        let a: [(CGImage, Note.Cat, CGFloat, CGFloat)] = [(sea(320, 200), .orange, 40, 34), (chart(320, 230), .white, 300, 20), (map(320, 180), .calico, 560, 42), (night(320, 240), .black, 48, 252), (chat(320, 190), .grey, 300, 268), (recipe(320, 220), .siamese, 560, 254)]
        let l = a.map { (Card(item($0.0, $0.1)), $0.2, $0.3) }; await SelfTest.nap(0.3)
        write(pic(820, 460) { g in box(g, R(x: 0, y: 0, width: 820, height: 460), 0, c(wall)); for (k, x, y) in l { image(g, shot(k.contentView!), R(x: x, y: y, width: k.frame.width, height: k.frame.height), shadow: true) } }, "cats")
    }
    static func all() async {
        let old = Prefs.d.string(forKey: "lang"); let only = ProcessInfo.processInfo.environment["ONLY"]; if only == nil || only == "en" { await cats() }
        for l in Lang.allCases where only == nil || only == l.rawValue { SelfTest.speak(l); await edit(l.rawValue); await pins(l.rawValue); await bar(l.rawValue, .all, "bar"); await bar(l.rawValue, .record, "record"); await long(l.rawValue); if ProcessInfo.processInfo.environment["FILM"] != nil { await film(l.rawValue) } }
        Prefs.d.set(old, forKey: "lang"); App.shared.speak()
    }

    // MARK: 標註

    static func marked(_ w: CGFloat, _ h: CGFloat) -> [Mark] {
        let red = Mark.colors[0], blue = Mark.colors[4]
        func m(_ t: Tool, _ p: [(CGFloat, CGFloat)], _ k: NSColor, _ s: Int = 2, _ f: Bool = false, _ x: String = "", _ n: Int = 1) -> Mark { var q = Mark(t, p.map { CGPoint(x: $0.0 * w, y: $0.1 * h) }, k, s, f); q.text = x; q.number = n; return q }
        return [m(.oval, [(0.585, 0.17), (0.835, 0.41)], red), m(.arrow, [(0.37, 0.52), (0.585, 0.36)], red, 2), m(.number, [(0.34, 0.54)], blue, 2, false, "", 1), m(.number, [(0.71, 0.29)], blue, 2, false, "", 2),
                m(.text, [(0.5, 0.64), (0.5, 0.64)], red, 2, true, say("在這裡等", "在这里等", "Meet here", "ここで待ってて")), m(.mosaic, [(0.05, 0.6), (0.27, 0.9)], red)]
    }
    static func edit(_ l: String) async {
        let i = map(640, 360), t = item(i, .calico); t.base = i; t.marks = marked(640, 360); Prefs.d.set("arrow", forKey: "tool"); Prefs.d.set(2, forKey: "markSize"); Prefs.d.set(0, forKey: "markColor"); Prefs.d.set(false, forKey: "markFill")
        let e = Editor.still(t, CGSize(width: 940, height: 540)), w = e.window; keep.append(e); keep.append(w); object_setClass(w, Lit.self); w.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopWindow)) - 1); w.collectionBehavior = [.ignoresCycle, .stationary]
        w.setFrameOrigin(NSPoint(x: 200, y: 200)); w.orderFrontRegardless(); NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: w); NotificationCenter.default.post(name: NSWindow.didBecomeMainNotification, object: w); e.fit(); await SelfTest.nap(0.5)
        guard let all = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false), let me = all.windows.first(where: { $0.windowID == CGWindowID(w.windowNumber) }) else { say2("no window"); w.orderOut(nil); return }
        let k = SCStreamConfiguration(); k.width = 1880; k.height = 1080; k.showsCursor = false; k.ignoreShadowsSingleWindow = true; k.colorSpaceName = CGColorSpace.sRGB
        if let i = try? await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: me), configuration: k) {
            write(pic(1000, 610) { g in box(g, R(x: 0, y: 0, width: 1000, height: 610), 0, c(wall)); image(g, i, R(x: 30, y: 30, width: 940, height: 540), shadow: true) }, "\(l)/edit")
        } else { say2("no picture") }
        w.orderOut(nil)
    }
    /// 看起來像正在用的視窗，其實沒有搶走鍵盤
    final class Lit: NSWindow { override var isKeyWindow: Bool { true }; override var isMainWindow: Bool { true }; @objc func hasKeyAppearance() -> Bool { true }; @objc func hasMainAppearance() -> Bool { true }; @objc func _hasActiveAppearance() -> Bool { true } }
    static func say2(_ s: String) { SelfTest.say(s) }

    // MARK: 釘在畫面上

    static func pins(_ l: String) async {
        let i = map(320, 200), s = Item(image: i, scale: 2); s.base = i; s.marks = marked(320, 200).map { var m = $0; m.size = 1; return m }
        let a = Pin.still(Desk(s).bake(), wide: 270, cat: .calico, over: true)
        let b = Pin.still(nil, say("週五 19:30\n海邊那家餐廳\n訂位名字：小橘", "周五 19:30\n海边那家餐厅\n订位名字：小橘", "Fri 7:30 PM\nThe place by the sea\nBooked under Ginger", "金曜 19:30\n海辺のレストラン\n予約名：みかん"), cat: .orange)
        let d = Pin.still(sea(320, 200), wide: 220, cat: .white, clear: 0.4, over: true), e = Pin.still(night(320, 240), cat: .black, small: true); await SelfTest.nap(0.4)
        write(pic(820, 400) { g in
            box(g, R(x: 0, y: 0, width: 820, height: 400), 0, c(wall)); window(g, R(x: 60, y: 34, width: 700, height: 420), bar: false); box(g, R(x: 100, y: 78, width: 210, height: 14), 5, c(0xCFD0D8)); lines(g, 100, 112, 620, 20, gap: 17)
            for (p, x, y) in [(a, CGFloat(96), CGFloat(128)), (d, 400, 196), (b, 572, 62), (e, 700, 296)] { image(g, shot(p.contentView!), R(x: x, y: y, width: p.frame.width, height: p.frame.height), shadow: true, p.alphaValue) }
        }, "\(l)/pins")
    }

    // MARK: 控制列、長截圖

    static var keep: [AnyObject] = []   // 視窗和標註留到結束，中途收掉會出錯
    static func veil(_ z: CGSize, _ r: R, _ k: Picker.Kind?, live: Bool = false) -> VeilView {
        let v = VeilView(frame: R(origin: .zero, size: z)); v.host = NSScreen.main!; let w = NSWindow(contentRect: R(x: -9000, y: -9000, width: z.width, height: z.height), styleMask: .borderless, backing: .buffered, defer: false); w.isReleasedWhenClosed = false; w.isOpaque = false; w.backgroundColor = .clear; w.contentView = v; keep.append(w)
        Picker.shared.pretend(k); if live { v.live(r) } else { drag(v, CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY)) }; return v
    }
    static func ev(_ v: NSView, _ t: NSEvent.EventType, _ p: CGPoint) -> NSEvent { NSEvent.mouseEvent(with: t, location: v.convert(p, to: nil), modifierFlags: [], timestamp: 0, windowNumber: v.window!.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
    static func drag(_ v: VeilView, _ a: CGPoint, _ b: CGPoint) { v.mouseDown(with: ev(v, .leftMouseDown, a)); v.mouseDragged(with: ev(v, .leftMouseDragged, b)) }
    static func hud(_ v: NSView) async -> CGImage {
        let w = NSWindow(contentRect: R(x: -9000, y: -9000, width: 10, height: 10), styleMask: .borderless, backing: .buffered, defer: false); w.isReleasedWhenClosed = false; w.appearance = NSAppearance(named: .darkAqua); w.isOpaque = false; w.backgroundColor = .clear
        w.contentView = v; w.setContentSize(v.fittingSize); await SelfTest.nap(0.15); v.layoutSubtreeIfNeeded(); let b = v.bitmapImageRepForCachingDisplay(in: v.bounds)!; v.cacheDisplay(in: v.bounds, to: b); return b.cgImage!
    }
    static func hud(_ g: CGContext, _ i: CGImage, mid x: CGFloat, _ y: CGFloat) { let r = R(x: (x - CGFloat(i.width) / 4).rounded(), y: y, width: CGFloat(i.width) / 2, height: CGFloat(i.height) / 2); g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: -5), blur: 18, color: c(0, 0.35)); box(g, r, 14, c(0x2C2C31, 0.97)); g.restoreGState(); image(g, i, r, round: 14) }

    /// 框好以後，下面那排控制列；錄影的另外一張
    static func bar(_ l: String, _ k: Picker.Kind, _ n: String) async {
        let r = R(x: 250, y: 56, width: 320, height: 200), z = CGSize(width: 820, height: 370), m = BarModel(); m.kind = k; m.size = r.size; let h = await hud(NSHostingView(rootView: BarView(m: m)))
        let v = veil(z, r, k); await SelfTest.nap(0.05); Picker.shared.pretend(nil); v.mouseUp(with: ev(v, .leftMouseUp, CGPoint(x: r.maxX, y: r.maxY))); Picker.shared.pretend(k); v.frozen = nil; let top = shot(v); Picker.shared.pretend(nil)
        write(pic(z.width, z.height) { g in
            box(g, R(origin: .zero, size: z), 0, c(wall)); window(g, R(x: 90, y: 12, width: 640, height: 420)); image(g, k == .record ? night(320, 200) : sea(320, 200), r); lines(g, 116, 62, 110, 13); lines(g, 594, 62, 110, 13); lines(g, 116, 280, 588, 9)
            image(g, top, R(origin: .zero, size: z)); hud(g, h, mid: 410, 268)
        }, "\(l)/\(n)")
    }
    /// 一頁很長的食譜
    static func page(_ w: CGFloat) -> CGImage { pic(w, 940) { g in
        box(g, R(x: 0, y: 0, width: w, height: 940), 0, c(0xFFFFFF)); image(g, recipe(w, 220), R(x: 0, y: 0, width: w, height: 220)); var y: CGFloat = 236
        for (i, k) in [0xF9C9B8, 0xCFE5C4, 0xB9D8EE, 0xFFE0A6].enumerated() { box(g, R(x: 14, y: y, width: w * 0.4, height: 9), 4, c(0xB7A99A)); box(g, R(x: 14, y: y + 22, width: 96, height: 72), 8, c(k)); box(g, R(x: 44, y: y + 40, width: 36, height: 36), 18, c(0xFFFFFF, 0.8)); lines(g, 122, y + 26, w - 138, 5, gap: 14); lines(g, 14, y + 106, w - 28, 3, gap: 14); y += CGFloat(i == 3 ? 160 : 172) }
    } }
    static func long(_ l: String) async {
        let p = page(300), r = R(x: 110, y: 62, width: 300, height: 260), k = Card(item(p, .calico)), h = await hud(Scroller.shared.barForTest(T("scroll.hint"))), v = veil(CGSize(width: 820, height: 500), r, nil, live: true); await SelfTest.nap(0.2); let top = shot(v)
        write(pic(820, 500) { g in
            box(g, R(x: 0, y: 0, width: 820, height: 500), 0, c(wall)); window(g, R(x: 100, y: 24, width: 320, height: 500)); image(g, p.cropping(to: R(x: 0, y: 500, width: 600, height: 880))!, R(x: 110, y: 62, width: 300, height: 440)); image(g, top, R(x: 0, y: 0, width: 820, height: 500)); hud(g, h, mid: 260, 334)
            g.setStrokeColor(CGColor(gray: 1, alpha: 0.95)); g.setLineWidth(5); g.setLineCap(.round); g.setLineJoin(.round); g.move(to: CGPoint(x: 508, y: 192)); g.addLine(to: CGPoint(x: 546, y: 192)); g.addLines(between: [CGPoint(x: 532, y: 178), CGPoint(x: 546, y: 192), CGPoint(x: 532, y: 206)]); g.strokePath()
            image(g, shot(k.contentView!), R(x: 574, y: ((500 - k.frame.height) / 2).rounded(), width: k.frame.width, height: k.frame.height), shadow: true)
        }, "\(l)/long"); say2("card \(k.frame.size)")
    }

    // MARK: 示範動圖

    /// 框一塊 → 貓卡片滑出來 → 直接拖進聊天視窗。每一格存成圖，docs/tools/gif.py 再接成 GIF
    static func film(_ l: String) async {
        let z = CGSize(width: 820, height: 460), s: CGFloat = 1.5, photo = R(x: 66, y: 84, width: 300, height: 188), shotPic = sea(300, 188), me = R(x: 520, y: 40, width: 260, height: 380)
        let k = Card(item(shotPic, .orange)), home = CGPoint(x: 16, y: z.height - 16 - k.frame.height), body = k.contentView!; await SelfTest.nap(0.3); let calm = shot(body); k.hello(); await SelfTest.nap(0.62); let wink = shot(body); await SelfTest.nap(0.3)
        let hot = CGPoint(x: home.x + 186, y: home.y + 98); over(body, CGPoint(x: 186, y: k.frame.height - 98)); await SelfTest.nap(0.3); let open = shot(body)
        let ask = say("剛剛那張照片可以傳給我嗎？", "刚刚那张照片可以发给我吗？", "Could you send me that photo?", "さっきの写真、送ってもらえますか？"), thanks = say("收到，謝謝！", "收到，谢谢！", "Got it, thanks!", "届きました。ありがとう！")
        func desk(_ sent: Int) -> CGImage { pic(z.width, z.height, s) { g in
            box(g, R(origin: .zero, size: z), 0, c(wall)); window(g, R(x: 40, y: 30, width: 440, height: 330)); image(g, shotPic, photo, round: 6); box(g, R(x: 384, y: 86, width: 74, height: 10), 5, c(0xCFD0D8)); lines(g, 384, 108, 74, 11); lines(g, 66, 290, 392, 4)
            window(g, me, bar: false); box(g, R(x: me.midX - 34, y: me.minY + 13, width: 68, height: 9), 5, c(0xD9DAE1)); box(g, R(x: me.minX, y: me.minY + 34, width: me.width, height: 1), 0, c(0xECECF0))
            func bubble(_ t: String, _ y: CGFloat) -> CGFloat { let b = text(t, .zero, 13, wide: 170, draw: false); box(g, R(x: me.minX + 14, y: y, width: b.width + 22, height: b.height + 14), 13, c(0xEDEEF2)); _ = text(t, CGPoint(x: me.minX + 25, y: y + 7), 13, wide: 170); return y + b.height + 14 }
            var y = bubble(ask, me.minY + 50) + 12; if sent > 0 { image(g, shotPic, R(x: me.maxX - 14 - 176, y: y, width: 176, height: 110), round: 13); y += 122 }; if sent > 1 { _ = bubble(thanks, y) }
            box(g, R(x: me.minX + 14, y: me.maxY - 40, width: me.width - 28, height: 26), 13, c(0xF3F3F6))
        } }
        let base = (0...2).map(desk); var n = 0, list: [[Any]] = []
        func put(_ ms: Int, _ d: Int = 0, _ f: (CGContext) -> Void) { let i = pic(z.width, z.height, s) { g in image(g, base[d], R(origin: .zero, size: z)); f(g) }; let name = "\(l)/film/\(String(format: "%03d", n))"; write(i, name, 1); list.append([name, ms]); n += 1 }
        func card(_ g: CGContext, _ i: CGImage, _ dx: CGFloat = 0, _ a: CGFloat = 1) { image(g, i, R(x: home.x + dx, y: home.y, width: k.frame.width, height: k.frame.height), shadow: true, a) }
        func ease(_ t: CGFloat) -> CGFloat { t * t * (3 - 2 * t) }
        func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
        func keys(_ g: CGContext) { for (i, q) in ["⌃", "⌘", "A"].enumerated() { let r = R(x: 356 + CGFloat(i) * 38, y: 400, width: 32, height: 32); g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: -2), blur: 6, color: c(0, 0.25)); box(g, r, 8, c(0xFFFFFF)); g.restoreGState(); let b = text(q, .zero, 16, .medium, draw: false); _ = text(q, CGPoint(x: r.midX - b.width / 2, y: r.midY - b.height / 2), 16, .medium) } }
        let from = CGPoint(x: 432, y: 330), a = CGPoint(x: photo.minX, y: photo.minY), b = CGPoint(x: photo.maxX, y: photo.maxY)
        put(800) { cursor($0, from) }
        put(600) { keys($0); cross($0, from) }
        for i in 1...8 { put(40) { keys($0); cross($0, mix(from, a, ease(CGFloat(i) / 8))) } }; put(160) { cross($0, a) }
        let v = VeilView(frame: R(origin: .zero, size: z)); v.host = NSScreen.main!; let w = NSWindow(contentRect: R(x: -9000, y: -9000, width: z.width, height: z.height), styleMask: .borderless, backing: .buffered, defer: false); w.isReleasedWhenClosed = false; w.contentView = v; keep.append(w); v.mouseDown(with: ev(v, .leftMouseDown, a))
        for i in 1...14 { let p = mix(a, b, ease(CGFloat(i) / 14)); v.mouseDragged(with: ev(v, .leftMouseDragged, p)); let q = shot(v, s); put(i == 14 ? 360 : 40) { image($0, q, R(origin: .zero, size: z)); cross($0, p) } }
        for i in 1...7 { let t = 1 - pow(1 - CGFloat(i) / 7, 3); put(40) { card($0, calm, -60 * (1 - t), t); cursor($0, b) } }
        put(260) { card($0, calm); cursor($0, b) }; put(280) { card($0, wink); cursor($0, b) }; put(300) { card($0, calm); cursor($0, b) }
        for i in 1...8 { let p = mix(b, hot, ease(CGFloat(i) / 8)); put(40) { card($0, p.y > home.y + 30 && p.x < home.x + 220 ? open : calm); cursor($0, p) } }
        put(1100) { card($0, open); cursor($0, hot) }
        let to = CGPoint(x: me.midX + 40, y: me.minY + 170)
        for i in 1...14 { let p = mix(hot, to, ease(CGFloat(i) / 14)); put(i == 14 ? 220 : 40) { card($0, calm, 0, 0.35); image($0, shotPic, R(x: p.x - 75, y: p.y - 47, width: 150, height: 94), round: 4, 0.85); cursor($0, p) } }
        for i in 1...4 { put(40, 1) { card($0, calm, -50 * CGFloat(i) / 4, 0.35 * (1 - CGFloat(i) / 4)); cursor($0, to) } }
        put(900, 1) { cursor($0, to) }; put(2000, 2) { cursor($0, to) }
        try? JSONSerialization.data(withJSONObject: list).write(to: out.appending(path: "\(l)-film.json"))
    }
}
