import AppKit
import Carbon.HIToolbox
import UniformTypeIdentifiers

/// 貼在畫面上的東西：截圖、圖檔、剪貼簿裡的圖或文字。預設是貓貓便利貼，也可以只留圖片本身
@MainActor final class Pin: NSPanel {
    private(set) static var all: [Pin] = []
    private let image: CGImage, scale: CGFloat, full: CGSize, words: String?, bare: Bool
    private(set) var cat: Note.Cat
    private var zoom: CGFloat = 1

    static func show(_ i: CGImage, scale: CGFloat, on s: NSScreen, cat: Note.Cat? = nil, words: String? = nil, at p: NSPoint? = nil) {
        let n = Pin(i, scale, s, cat ?? .next(), words, p); all.append(n); n.orderFrontRegardless(); n.view.hello()
    }
    private init(_ i: CGImage, _ k: CGFloat, _ s: NSScreen, _ c: Note.Cat, _ w: String?, _ p: NSPoint?) {
        image = i; scale = k; words = w; cat = c; bare = !Prefs.on("pinCat")
        let z = CGSize(width: CGFloat(i.width) / k, height: CGFloat(i.height) / k), v = s.visibleFrame
        full = z; zoom = min(1, v.width * 0.6 / z.width, v.height * 0.7 / z.height); let f = Self.size(z, zoom, bare)
        // 指定位置就放在那附近；同一個地方已經有了就往右下錯開一點
        var o = p.map { NSPoint(x: $0.x - f.width / 2, y: $0.y - f.height / 2) } ?? NSPoint(x: v.midX - f.width / 2, y: v.midY - f.height / 2)
        while Self.all.contains(where: { hypot($0.frame.minX - o.x, $0.frame.maxY - o.y - f.height) < 14 }) { o.x += 24; o.y -= 24 }
        o.x = min(max(o.x, v.minX + 8), max(v.minX + 8, v.maxX - f.width - 8)); o.y = min(max(o.y, v.minY + 8), max(v.minY + 8, v.maxY - f.height - 8))
        super.init(contentRect: CGRect(x: o.x.rounded(), y: o.y.rounded(), width: f.width, height: f.height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating; isOpaque = false; backgroundColor = .clear; hasShadow = true; isReleasedWhenClosed = false; hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]; contentView = PinView(self)
    }
    private var view: PinView { contentView as! PinView }
    #if SELFTEST
    /// 不放上螢幕，只拿來畫圖
    static func still(_ i: CGImage?, _ t: String? = nil, wide: CGFloat? = nil, cat: Note.Cat, clear a: CGFloat = 1, over: Bool = false, small: Bool = false) -> Pin {
        let s = NSScreen.main!, i = i ?? page(t!, s)!, p = Pin(i, t == nil ? 2 : 3, s, cat, t, nil); p.alphaValue = a
        if let wide { p.zoom = (wide - Note.edge * 2) / p.full.width; p.setFrame(CGRect(origin: .zero, size: size(p.full, p.zoom, false)), display: false) }
        if small { p.small = true; p.setFrame(CGRect(origin: .zero, size: headSize), display: false) }
        p.view.dress(); if over { p.view.mouseEntered(with: NSEvent()) }; return p
    }
    #endif
    /// 圖放大縮小，貓不變
    private static func size(_ z: CGSize, _ k: CGFloat, _ bare: Bool) -> CGSize {
        let w = (z.width * k).rounded(), h = (z.height * k).rounded()
        return bare ? CGSize(width: max(60, w), height: max(40, h)) : CGSize(width: max(96, w + Note.edge * 2), height: max(20, h) + Note.edge + Note.strip + Note.ear)
    }

    // MARK: 剪貼簿

    /// 圖檔、圖、文字，依序找；都沒有就回 false
    static func paste(_ b: NSPasteboard = .general) -> Bool {
        if b.types?.contains(NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")) == true { return false }   // 密碼管理程式標成機密的不貼
        let s = NSScreen.underMouse, p = NSEvent.mouseLocation
        let files = (b.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true, .urlReadingContentsConformToTypes: [UTType.image.identifier]]) as? [URL] ?? []).prefix(6).compactMap { Pic.read($0) }
        if !files.isEmpty { for i in files { show(i, scale: s.backingScaleFactor, on: s, at: p) }; return true }
        if b.availableType(from: [.png, .tiff]) != nil, let i = NSImage(pasteboard: b), let c = i.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            show(c, scale: max(1, (CGFloat(c.width) / max(1, i.size.width)).rounded()), on: s, at: p); return true
        }
        guard let t = b.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty, let i = page(t, s) else { return false }
        show(i, scale: 3, on: s, words: t, at: p); return true
    }
    /// 把文字寫在白紙上；太長的到螢幕六成高為止，最後一行用…收尾
    private static func page(_ t: String, _ s: NSScreen) -> CGImage? {
        let q = NSMutableParagraphStyle(); q.lineSpacing = 3; q.lineBreakMode = .byWordWrapping
        let a = NSAttributedString(string: String(t.prefix(6000)), attributes: [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor(white: 0.16, alpha: 1), .paragraphStyle: q])
        let m: CGFloat = 12, o: NSString.DrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine], b = a.boundingRect(with: CGSize(width: 320, height: s.visibleFrame.height * 0.6), options: o)
        let w = max(70, b.width.rounded(.up)) + m * 2, h = b.height.rounded(.up) + m * 2
        guard let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * 3), pixelsHigh: Int(h * 3), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        r.size = NSSize(width: w, height: h); NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
        NSColor.white.setFill(); NSRect(x: 0, y: 0, width: w, height: h).fill(); a.draw(with: NSRect(x: m, y: m, width: w - m * 2, height: h - m * 2), options: o, context: nil)
        NSGraphicsContext.restoreGraphicsState(); return r.cgImage
    }

    // MARK: 操作

    override var canBecomeKey: Bool { true }
    override func keyDown(with e: NSEvent) { if Int(e.keyCode) == kVK_Escape { shut() } }
    override func performKeyEquivalent(with e: NSEvent) -> Bool {
        guard e.modifierFlags.contains(.command) else { return false }
        switch e.charactersIgnoringModifiers {
        case "w": shut(); case "c": copyIt(); case "s": saveIt()
        case "=", "+": zoomBy(1.1); case "-": zoomBy(1 / 1.1); case "0": real()
        default: return false }
        return true
    }
    @objc func shut() { orderOut(nil); Self.all.removeAll { $0 === self } }
    @objc func shutAll() { Self.all.forEach { $0.orderOut(nil) }; Self.all = [] }
    @objc func copyIt() { if let words { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(words, forType: .string) } else { Item(image: image, scale: scale).copy() } }
    @objc func saveIt() { Item(image: image, scale: scale).save() }
    @objc func swap() { cat = cat.after; view.dress(); view.hello() }
    @objc func fade(_ i: NSMenuItem) { clear(CGFloat(i.tag) / 100) }
    @objc func real() { zoomBy(1 / zoom) }
    /// 不透明度，最淡留兩成才找得到
    func clear(_ a: CGFloat) { alphaValue = min(max(a, 0.2), 1); view.faded() }

    /// 從 f 拉成 z 倍；拉哪一邊，對面那邊就不動（x、y：-1 左／下，0 沒拉，1 右／上）
    private func resize(_ z: CGFloat, from f: CGRect, _ x: Int, _ y: Int) {
        guard !small else { return }
        zoom = min(max(z, 60 / max(full.width, full.height)), 4); let w = Self.size(full, zoom, bare)
        setFrame(CGRect(x: (x < 0 ? f.maxX - w.width : f.minX).rounded(), y: (y > 0 ? f.minY : f.maxY - w.height).rounded(), width: w.width, height: w.height), display: true); view.told("\(Int((zoom * 100).rounded()))%")
    }
    /// 滑鼠在上面就以滑鼠那一點為中心放大縮小
    func zoomBy(_ k: CGFloat) {
        guard !small else { return }
        let m = Self.mouse(), c = frame.contains(m) ? m : CGPoint(x: frame.midX, y: frame.midY), a = (c.x - frame.minX) / frame.width, b = (c.y - frame.minY) / frame.height, o = zoom
        zoom = min(max(zoom * k, 60 / max(full.width, full.height)), 4); guard o != zoom else { return }
        let w = Self.size(full, zoom, bare); setFrame(CGRect(x: c.x - a * w.width, y: c.y - b * w.height, width: w.width, height: w.height), display: true); view.told("\(Int((zoom * 100).rounded()))%")
    }
    /// 測試時可以換掉
    static var mouse: () -> NSPoint = { NSEvent.mouseLocation }

    // MARK: 收成貓頭

    private(set) var small = false
    private var moving = false, nook: (open: CGRect, head: NSPoint)?
    /// 收起來的貓頭和展開時一樣大、也在同一個地方：seat 是臉的原點離小視窗左下角多遠
    private static let seat = CGPoint(x: (-Note.headBox.minX * Note.k).rounded(.up), y: (-Note.headBox.minY * Note.k).rounded(.up))
    private static let headSize = CGSize(width: seat.x + (Note.headBox.maxX * Note.k).rounded(.up), height: seat.y + (Note.headBox.maxY * Note.k).rounded(.up))
    @objc func fold() {
        guard !moving else { return }; moving = true
        let v = (screen ?? .underMouse).visibleFrame, tiny = CGSize(width: 96, height: Note.ear + Note.strip + Note.edge + 20)
        func at(_ p: NSPoint, _ z: CGSize) -> CGRect { CGRect(x: p.x, y: p.y - z.height, width: z.width, height: z.height) }   // p 是展開時的左上角
        func seated(_ p: NSPoint) -> CGRect { CGRect(origin: NSPoint(x: p.x - Self.seat.x, y: p.y - Note.ear - Self.seat.y), size: Self.headSize) }
        func go(_ r: CGRect, then f: @escaping () -> Void) {
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.2; $0.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut); animator().setFrame(r, display: true) }) { MainActor.assumeIsolated { f() } }
        }
        if small {
            // 從角落展開時可能要往裡面挪；記住原來的位置，沒再搬動的話收起來時回到那裡
            let p = NSPoint(x: frame.minX + Self.seat.x, y: frame.minY + Self.seat.y + Note.ear), z = Self.size(full, zoom, bare); var r = at(p, z)
            r.origin.x = min(max(r.minX, v.minX + 8), max(v.minX + 8, v.maxX - z.width - 8)); r.origin.y = max(min(r.minY, v.maxY - z.height), v.minY + 8); r.origin.x.round(); r.origin.y.round()
            small = false; setFrame(at(p, tiny), display: false); view.dress(); go(r) { self.moving = false; self.nook = (self.frame, p); self.view.hello() }
        } else {
            var p = NSPoint(x: frame.minX, y: frame.maxY); if let n = nook, n.open == frame { p = n.head }; nook = nil; view.quiet()
            go(at(p, tiny)) { self.small = true; self.setFrame(seated(p), display: false); self.view.dress(); self.display(); self.moving = false; self.view.hello() }
        }
    }

    // MARK: 畫面

    private final class PinView: NSView {
        unowned let pin: Pin
        private let paper = CAShapeLayer(), pic = CALayer(), grip = CAShapeLayer(), plate = CALayer(), sign = Sign(labelWithString: ""); private var face: CALayer?, eye: CAShapeLayer?
        private var x: Knob!, dim: Dimmer!
        private var press: NSEvent?, pull: (x: Int, y: Int, at: NSPoint, frame: CGRect, zoom: CGFloat)?, hush: DispatchWorkItem?
        init(_ p: Pin) {
            pin = p; super.init(frame: CGRect(origin: .zero, size: p.frame.size)); wantsLayer = true
            pic.contents = p.image; pic.contentsGravity = .resizeAspect; pic.masksToBounds = true; pic.cornerCurve = .continuous; pic.borderWidth = 0.5; pic.borderColor = CGColor(gray: 0, alpha: p.bare ? 0.25 : 0.1); pic.cornerRadius = p.bare ? 7 : Note.round - Note.edge
            layer!.addSublayer(paper); if !p.bare { pic.backgroundColor = CGColor(gray: 1, alpha: 1) }; layer!.addSublayer(pic)
            // 右下角兩條斜線：可以拉
            let g = CGMutablePath(); for d in [CGFloat(9), 4.5] { g.move(to: CGPoint(x: 11 - d, y: 0)); g.addLine(to: CGPoint(x: 11, y: d)) }
            grip.path = g; grip.strokeColor = CGColor(gray: 0.45, alpha: 1); grip.lineWidth = 1.6; grip.lineCap = .round; grip.shadowColor = .white; grip.shadowOpacity = 1; grip.shadowRadius = 1.5; grip.shadowOffset = .zero; grip.opacity = 0; grip.zPosition = 2; layer!.addSublayer(grip)
            let k: CGFloat = p.bare ? 22 : 16; x = Knob(symbol: "xmark", tip: T("close"), at: CGRect(x: 0, y: 0, width: k, height: k)) { [unowned p] in p.shut() }
            plate.backgroundColor = CGColor(gray: 0, alpha: 0.6); plate.cornerRadius = 11; plate.opacity = 0; layer!.addSublayer(plate); sign.alignment = p.bare ? .center : .right
            dim = Dimmer { [unowned p] in p.clear($0) }; sign.font = .monospacedDigitSystemFont(ofSize: 10, weight: .semibold);
            for v in [x, dim, sign] as [NSView] { v.alphaValue = 0; addSubview(v) }
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self)); dress()
        }
        required init?(coder: NSCoder) { nil }

        private var head: CGRect { pin.bare ? .null : CGRect(x: 0, y: bounds.height - Note.ear - Note.strip, width: 92 * Note.k, height: Note.ear + Note.strip) }
        /// 換上這隻貓的毛色和臉；收起來時只有一顆頭
        func dress() {
            CATransaction.begin(); CATransaction.setDisableActions(true); face?.removeFromSuperlayer(); face = nil; eye = nil
            let cat = pin.small || !pin.bare; paper.fillColor = pin.cat.paper; paper.isHidden = !cat; pic.isHidden = pin.small; grip.isHidden = pin.small
            for v in [x, dim, sign] as [NSView] { v.isHidden = pin.small }
            if cat { let (f, e) = Note.face(0, pin.cat); f.zPosition = 1; layer!.addSublayer(f); face = f; eye = e }
            dim.bed = pin.bare; sign.textColor = pin.bare ? .white : NSColor(cgColor: pin.cat.words); dim.tint = pin.bare ? .white : pin.cat.collar; x.tint = pin.bare ? NSColor.coral.cgColor : pin.cat.collar
            toolTip = pin.small ? pin.words.map { String($0.prefix(80)) } ?? T("pin.openTip") : nil
            CATransaction.commit(); place()
        }
        private func place() {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            if pin.small {
                var t = CGAffineTransform(translationX: Pin.seat.x, y: Pin.seat.y).scaledBy(x: Note.k, y: Note.k); paper.path = Note.head.copy(using: &t); face?.position = Pin.seat
            } else {
                let w = bounds.width; var mid = bounds.maxY - 18, right = w - 7
                if pin.bare { pic.frame = bounds; x.setFrameOrigin(NSPoint(x: 7, y: bounds.maxY - 29)) } else {
                    let top = bounds.height - Note.ear; paper.path = Note.outline(w, top); face?.position = CGPoint(x: 0, y: top)
                    pic.frame = CGRect(x: Note.edge, y: Note.edge, width: w - Note.edge * 2, height: top - Note.strip - Note.edge)
                    mid = (top - Note.strip / 2 - 0.5).rounded(); x.setFrameOrigin(NSPoint(x: w - 23, y: mid - 8)); right = w - 29
                }
                let room = right - (pin.bare ? 40 : 50); dim.isHidden = room < 70; dim.frame = CGRect(x: right - 74, y: mid - 9, width: 74, height: 18); dim.value = pin.alphaValue
                // 只有圖的時候，幾％寫在圖中間的深色底上，白圖黑圖都看得清楚
                if pin.bare { plate.frame = CGRect(x: (w / 2 - 26).rounded(), y: (bounds.midY - 11).rounded(), width: 52, height: 22); sign.frame = CGRect(x: plate.frame.minX, y: plate.frame.minY + 4, width: 52, height: 14) } else { sign.frame = CGRect(x: right - 44, y: mid - 7, width: 44, height: 14) }
                grip.position = CGPoint(x: pic.frame.maxX - 16, y: pic.frame.minY + 5)
            }
            CATransaction.commit(); pin.invalidateShadow()
        }
        override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); if dim != nil { place() } }

        // 貓的反應和小控制項

        private var over = false
        func hello() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.wink(true); DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { if self?.over == false { self?.wink(false) } } } }
        private func wink(_ on: Bool) { if let eye { Note.wink(eye, on) } }
        private func show(_ on: Bool) { let a: CGFloat = on ? 1 : 0; NSAnimationContext.runAnimationGroup { $0.duration = 0.12; x.animator().alphaValue = a; dim.animator().alphaValue = hush == nil || dim.busy ? a : 0 }; grip.opacity = Float(a) }
        func quiet() { hush?.cancel(); hush = nil; sign.alphaValue = 0; plate.opacity = 0; x.alphaValue = 0; dim.alphaValue = 0; grip.opacity = 0 }
        /// 變淡時腳印看得到就跟著腳印，看不到才寫幾％
        func faded() {
            if over, !dim.isHidden { dim.value = pin.alphaValue; if hush != nil { hush?.cancel(); hush = nil; sign.alphaValue = 0; plate.opacity = 0; show(true) } } else { told("\(Int((pin.alphaValue * 100).rounded()))%") }
        }
        /// 縮放時在貓旁邊寫一下幾％
        func told(_ s: String) {
            guard !pin.small else { return }; dim.value = pin.alphaValue; guard !dim.busy else { return }
            hush?.cancel(); sign.stringValue = s; sign.alphaValue = 1; if pin.bare { plate.opacity = 1 }; dim.alphaValue = 0
            let w = DispatchWorkItem { [weak self] in guard let self else { return }; hush = nil; sign.alphaValue = 0; plate.opacity = 0; show(over) }; hush = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: w)
        }

        // 滑鼠

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }
        override func mouseEntered(with e: NSEvent) { over = true; if !pin.small { show(true) }; wink(true) }
        override func mouseExited(with e: NSEvent) { over = false; if !pin.small, pull == nil, !dim.busy { show(false) }; wink(false) }
        /// 靠近哪一邊
        private func side(_ p: CGPoint) -> (Int, Int)? {
            guard !pin.small, !head.contains(p) else { return nil }
            let r = pin.bare ? bounds : CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - Note.ear); guard r.contains(p) else { return nil }
            let l = p.x - r.minX, g = r.maxX - p.x, b = p.y - r.minY, t = r.maxY - p.y, m: CGFloat = 6, c: CGFloat = 18
            guard min(l, g, b, t) < m || (g < c && b < c) else { return nil }
            return (l < c && l <= g && (l < m || min(b, t) < m) ? -1 : g < c && (g < m || min(b, t) < m || b < c) ? 1 : 0, b < c && b <= t && (b < m || min(l, g) < m || g < c) ? -1 : t < c && (t < m || min(l, g) < m) ? 1 : 0)
        }
        override func mouseMoved(with e: NSEvent) {
            guard let s = side(convert(e.locationInWindow, from: nil)) else { NSCursor.arrow.set(); return }
            let q: [String: NSCursor.FrameResizePosition] = ["-1,1": .topLeft, "0,1": .top, "1,1": .topRight, "1,0": .right, "1,-1": .bottomRight, "0,-1": .bottom, "-1,-1": .bottomLeft, "-1,0": .left]
            if let k = q["\(s.0),\(s.1)"] { NSCursor.frameResize(position: k, directions: .all).set() }
        }
        override func mouseDown(with e: NSEvent) {
            let p = convert(e.locationInWindow, from: nil); press = nil; pull = nil; pin.makeKey()
            if pin.small || head.contains(p) { press = e; return }                       // 貓頭：點一下收起來／展開，按著拖是搬動
            if let s = side(p) { pull = (s.0, s.1, Pin.mouse(), pin.frame, pin.zoom); return }
            if e.clickCount == 2 { pin.fold() } else { pin.performDrag(with: e) }
        }
        override func mouseDragged(with e: NSEvent) {
            if let d = press, hypot(e.locationInWindow.x - d.locationInWindow.x, e.locationInWindow.y - d.locationInWindow.y) > 3 { press = nil; pin.performDrag(with: d); return }
            guard let s = pull else { return }
            let m = Pin.mouse(), w = pin.full.width * s.zoom, h = pin.full.height * s.zoom, dx = (m.x - s.at.x) * CGFloat(s.x), dy = (m.y - s.at.y) * CGFloat(s.y)
            let k = s.x != 0 && s.y != 0 ? 1 + (w * dx + h * dy) / (w * w + h * h) : s.x != 0 ? 1 + dx / w : 1 + dy / h   // 拉角落：照對角線算
            pin.resize(s.zoom * k, from: s.frame, s.x, s.y)
        }
        override func mouseUp(with e: NSEvent) { if press != nil, e.clickCount < 2 { pin.fold() }; press = nil; if pull != nil { pull = nil; if !over { show(false) } } }
        override func magnify(with e: NSEvent) { pin.zoomBy(1 + e.magnification) }
        /// 捲動縮放；按住 ⌥ 捲是調淡
        override func scrollWheel(with e: NSEvent) {
            let d = e.scrollingDeltaY * (e.hasPreciseScrollingDeltas ? 0.004 : 0.04); guard d != 0 else { return }
            if e.modifierFlags.contains(.option) { pin.clear(pin.alphaValue + d) } else if e.momentumPhase.isEmpty { pin.zoomBy(max(0.5, 1 + d)) }
        }
        override func menu(for e: NSEvent) -> NSMenu? {
            let m = NSMenu()
            func add(_ s: String, _ a: Selector) { m.addItem(withTitle: s, action: a, keyEquivalent: "").target = pin }
            add(T("copy"), #selector(Pin.copyIt)); add(T("save"), #selector(Pin.saveIt))
            m.addItem(.separator()); add(pin.small ? T("pin.unfold") : T("pin.fold"), #selector(Pin.fold)); if pin.small || !pin.bare { add(T("pin.swap"), #selector(Pin.swap)) }; if !pin.small { add(T("pin.real"), #selector(Pin.real)) }
            m.addItem(.separator()); for n in [100, 80, 60, 40, 20] { let i = m.addItem(withTitle: T("pin.opacity", n), action: #selector(Pin.fade), keyEquivalent: ""); i.tag = n; i.target = pin; i.state = Int((pin.alphaValue * 100).rounded()) == n ? .on : .off }
            m.addItem(.separator()); add(T("close"), #selector(Pin.shut)); if Pin.all.count > 1 { add(T("closeAll"), #selector(Pin.shutAll)) }
            return m
        }
    }
}

/// 只給看的字：平常透明但蓋在腳印上，不能攔滑鼠
private final class Sign: NSTextField { override func hitTest(_ point: NSPoint) -> NSView? { nil } }

/// 調透明度：一排五個貓腳印，越多越不透明，一個是兩成
private final class Dimmer: NSView {
    var value: CGFloat = 1 { didSet { draw(old: oldValue) } }
    /// 腳印的顏色，跟著項圈
    var tint = NSColor.coral.cgColor { didSet { paws.forEach { $0.fillColor = tint }; draw(old: value) } }
    /// 直接浮在圖上時墊一塊深色
    var bed = false { didSet { layer!.backgroundColor = bed ? CGColor(gray: 0, alpha: 0.6) : nil; layer!.cornerRadius = 9 } }
    private(set) var busy = false
    private let change: (CGFloat) -> Void, paws = (0..<5).map { _ in CAShapeLayer() }
    private static let step: CGFloat = 13.6
    /// 一個腳印，腳趾朝上，中心在原點
    private static let paw: CGPath = {
        let p = CGMutablePath(); p.move(to: CGPoint(x: 0, y: 0.7))
        p.addCurve(to: CGPoint(x: 3.5, y: -3.1), control1: CGPoint(x: 1.7, y: 0.7), control2: CGPoint(x: 3.2, y: -1.4)); p.addCurve(to: CGPoint(x: 0, y: -4.3), control1: CGPoint(x: 3.9, y: -5.4), control2: CGPoint(x: 1.6, y: -4.7))
        p.addCurve(to: CGPoint(x: -3.5, y: -3.1), control1: CGPoint(x: -1.6, y: -4.7), control2: CGPoint(x: -3.9, y: -5.4)); p.addCurve(to: CGPoint(x: 0, y: 0.7), control1: CGPoint(x: -3.2, y: -1.4), control2: CGPoint(x: -1.7, y: 0.7)); p.closeSubpath()
        for (x, y, a) in [(-4.4, 0.5, 0.45), (-1.65, 3.2, 0.12), (1.65, 3.2, -0.12), (4.4, 0.5, -0.45)] as [(CGFloat, CGFloat, CGFloat)] { p.addEllipse(in: CGRect(x: -1.15, y: -1.6, width: 2.3, height: 3.2), transform: CGAffineTransform(translationX: x, y: y).rotated(by: a)) }
        return p
    }()
    init(_ f: @escaping (CGFloat) -> Void) {
        change = f; super.init(frame: CGRect(x: 0, y: 0, width: 74, height: 18)); wantsLayer = true; toolTip = T("pin.paws")
        for (i, l) in paws.enumerated() { l.path = Self.paw; l.fillColor = tint; l.setAffineTransform(CGAffineTransform(rotationAngle: i % 2 == 0 ? -0.12 : -0.5)); layer!.addSublayer(l) }
        draw(old: 1); setAccessibilityRole(.slider); setAccessibilityLabel(T("pin.pawsName"))
    }
    required init?(coder: NSCoder) { nil }
    private func draw(old: CGFloat) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (i, l) in paws.enumerated() {
            func on(_ v: CGFloat) -> CGFloat { min(max((v / 0.2 - CGFloat(i)), 0), 1) }
            l.position = CGPoint(x: bounds.midX + CGFloat(i - 2) * Self.step, y: bounds.midY + (i % 2 == 0 ? 1.4 : -1.4)); let a = on(value); l.opacity = Float(0.24 + 0.76 * a)
            // 剛踩上去的那個彈一下
            if on(old) < 0.5, a >= 0.5, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { let k = CAKeyframeAnimation(keyPath: "transform.scale"); k.values = [0.5, 1.25, 1]; k.keyTimes = [0, 0.6, 1]; k.duration = 0.2; l.add(k, forKey: "step") }
        }
        CATransaction.commit(); setAccessibilityValue("\(Int((value * 100).rounded()))%")
    }
    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); draw(old: value) }
    override func hitTest(_ p: NSPoint) -> NSView? { !isHidden && alphaValue > 0.3 && frame.contains(p) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    /// 點到或滑到第幾個就踩到第幾個
    private func to(_ e: NSEvent) { let x = convert(e.locationInWindow, from: nil).x, n = Int(((x - bounds.midX) / Self.step + 2.5).rounded(.down)); change(CGFloat(min(max(n, 0), 4) + 1) * 0.2) }
    override func mouseDown(with e: NSEvent) { busy = true; to(e) }
    override func mouseDragged(with e: NSEvent) { to(e) }
    override func mouseUp(with e: NSEvent) { busy = false }
}
