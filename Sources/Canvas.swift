import AppKit
import Carbon.HIToolbox

/// 標註的狀態，工具列和畫布一起看它
@MainActor final class Desk: ObservableObject {
    struct Page: Equatable { var marks: [Mark] = []; var crop: CGRect? }
    let item: Item, base: CGImage, full: CGRect
    @Published var tool: Tool = Tool(rawValue: Prefs.d.string(forKey: "tool") ?? "") ?? .box { didSet { if tool != oldValue { canvas?.toolChanged(from: oldValue) }; if tool != .crop, tool != .pick { Prefs.d.set(tool.rawValue, forKey: "tool") } } }
    @Published var color: NSColor { didSet { touch { $0.color = self.color } } }
    @Published var size = Prefs.d.integer(forKey: "markSize") { didSet { Prefs.d.set(size, forKey: "markSize"); touch { $0.size = self.size } } }
    @Published var fill = Prefs.d.bool(forKey: "markFill") { didSet { Prefs.d.set(fill, forKey: "markFill"); touch { if $0.tool.fills { $0.fill = self.fill } } } }
    @Published var page: Page { didSet { canvas?.pageChanged(from: oldValue) } }
    @Published var chosen: UUID? { didSet { if chosen != oldValue { canvas?.redraw(ids: [chosen, oldValue]) } } }
    @Published var zoom: CGFloat = 1
    @Published private(set) var past: [Page] = []
    @Published private(set) var next: [Page] = []
    weak var canvas: Canvas?
    private var quiet = false

    init(_ t: Item) {
        item = t; base = t.base ?? t.image!; full = CGRect(x: 0, y: 0, width: CGFloat(base.width) / t.scale, height: CGFloat(base.height) / t.scale)
        page = Page(marks: t.marks, crop: t.crop); let n = Prefs.d.integer(forKey: "markColor"); color = Mark.colors[Mark.colors.indices.contains(n) ? n : 0]
    }
    func keep() { past.append(page); next = []; if past.count > 60 { past.removeFirst() } }
    func undo() { guard let p = past.popLast() else { return }; next.append(page); chosen = nil; page = p }
    func redo() { guard let p = next.popLast() else { return }; past.append(page); chosen = nil; page = p }
    /// 換顏色粗細時，選著的那個跟著換
    private func touch(_ f: (inout Mark) -> Void) {
        guard !quiet, let i = page.marks.firstIndex(where: { $0.id == chosen }) else { canvas?.restyle(); return }
        var m = page.marks[i]; f(&m); if m != page.marks[i] { keep(); page.marks[i] = m }
    }
    /// 選到一個標註時，工具列顯示它的樣子
    func choose(_ m: Mark?) {
        quiet = true; if let m { color = m.color; if m.tool != .marker { size = m.size }; if m.tool.fills { fill = m.fill } }; quiet = false; chosen = m?.id
    }
    func delete() { guard let i = page.marks.firstIndex(where: { $0.id == chosen }) else { return }; keep(); page.marks.remove(at: i); chosen = nil }
    var view: CGRect { tool == .crop ? full : page.crop ?? full }
    func bake() -> CGImage { canvas?.endText(); return Baker.bake(base, item.scale, page.marks, page.crop) }
}

/// 底圖一層、標註一層：畫線時只重畫標註，長截圖才不會卡
final class Canvas: NSView, NSTextViewDelegate {
    let desk: Desk
    private let photo: Photo, ink: Ink
    private var live: Mark?, grab: Grab?, start = CGPoint.zero, moved = false, editor: NSTextView?, editing: Mark?, newborn: UUID?, blocks: [UUID: (CGRect, Int, CGImage)] = [:]
    private enum Grab { case draw, move(Mark), knob(Int, Mark), crop(Int, CGRect), cropMove(CGRect), cropNew }
    private(set) var cropping: CGRect?

    init(_ d: Desk) {
        desk = d; photo = Photo(d); ink = Ink(); super.init(frame: CGRect(origin: .zero, size: d.view.size))
        ink.canvas = self; photo.canvas = self; for v in [photo, ink] as [NSView] { v.autoresizingMask = [.width, .height]; v.frame = bounds; addSubview(v) }
        d.canvas = self; fit(); registerForDraggedTypes([])
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .cursorUpdate, .activeInKeyWindow, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? { let h = super.hitTest(p); return h == nil ? nil : (h === editor ? h : self) }

    private var zoom: CGFloat { enclosingScrollView?.magnification ?? 1 }
    /// 畫布只露出裁切後的那一塊；座標一律是整張圖的點
    private func fit() {
        let r = desk.view; setFrameSize(r.size)
        for v in [photo, ink] as [NSView] { v.frame = bounds; v.setBoundsSize(r.size); v.setBoundsOrigin(r.origin); v.needsDisplay = true }
    }
    func redraw(_ r: CGRect? = nil) { ink.setNeedsDisplay(r ?? ink.visibleRect) }
    func redraw(ids: [UUID?]) { for m in desk.page.marks where ids.contains(m.id) { ink.setNeedsDisplay(m.area) } }
    /// 只重畫有變的標註；螢光筆跟底圖畫在一起，疊色才會和存出來的一樣
    func pageChanged(from o: Desk.Page) {
        if o.crop != desk.page.crop, desk.tool != .crop { fit(); onFit?() }
        for m in Set(o.marks.map(\.id)).union(desk.page.marks.map(\.id)) {
            let a = o.marks.first { $0.id == m }, b = desk.page.marks.first { $0.id == m }
            if a != b { for x in [a, b].compactMap({ $0 }) { ink.setNeedsDisplay(x.area); if x.tool == .marker { photo.setNeedsDisplay(x.area) } } }
        }
    }
    fileprivate var glows: [Mark] { (desk.page.marks + (live.map { [$0] } ?? [])).filter { $0.tool == .marker } }
    var onFit: (() -> Void)?
    func toolChanged(from o: Tool) {
        endText()
        if desk.tool == .crop { desk.chosen = nil; cropping = desk.page.crop ?? desk.full; fit(); onFit?() }
        else if o == .crop { applyCrop(); fit(); onFit?() }
        if desk.tool != .pick { desk.chosen = nil }
        redraw()
    }
    private func applyCrop() {
        guard let c = cropping else { return }; cropping = nil
        let q = c.intersection(desk.full).integral.intersection(desk.full), n: CGRect? = q == desk.full || q.width < 4 || q.height < 4 ? nil : q
        if n != desk.page.crop { desk.keep(); desk.page.crop = n }
    }
    func cancelCrop() { cropping = desk.page.crop; desk.tool = .pick }

    // MARK: 畫

    func paint(_ c: CGContext, _ dirty: CGRect) {
        for m in desk.page.marks + (live.map { [$0] } ?? []) where m.id != editing?.id && m.tool != .marker && m.area.intersects(dirty) {
            m.draw(c) { r in
                if let b = blocks[m.id], b.0 == r, b.1 == m.size { return b.2 }
                guard let i = Baker.blocks(desk.base, desk.item.scale, r, m.size, seed: m.id) else { return nil }; blocks[m.id] = (r, m.size, i); return i
            }
        }
        let z = 1 / zoom
        if let m = desk.page.marks.first(where: { $0.id == desk.chosen }), m.id != editing?.id {
            if m.knobs.isEmpty { c.setStrokeColor(NSColor.coral.cgColor); c.setLineWidth(1.5 * z); c.setLineDash(phase: 0, lengths: [5 * z, 4 * z]); c.stroke(m.rect.insetBy(dx: -5 * z, dy: -5 * z)); c.setLineDash(phase: 0, lengths: []) }
            for p in m.knobs { dot(c, p, z) }
        }
        if let r = cropping {
            c.setFillColor(CGColor(gray: 0, alpha: 0.5)); c.addRect(desk.full.insetBy(dx: -4, dy: -4)); c.addRect(r); c.fillPath(using: .evenOdd)
            c.setStrokeColor(CGColor(gray: 1, alpha: 0.35)); c.setLineWidth(z)
            for i in 1...2 { let k = CGFloat(i) / 3; c.move(to: CGPoint(x: r.minX + r.width * k, y: r.minY)); c.addLine(to: CGPoint(x: r.minX + r.width * k, y: r.maxY)); c.move(to: CGPoint(x: r.minX, y: r.minY + r.height * k)); c.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * k)) }
            c.strokePath(); c.setStrokeColor(.white); c.setLineWidth(1.5 * z); c.stroke(r); for p in VeilView.knobs(r) { dot(c, p, z) }
        }
    }
    private func dot(_ c: CGContext, _ p: CGPoint, _ z: CGFloat) {
        let r = CGRect(x: p.x - 5 * z, y: p.y - 5 * z, width: 10 * z, height: 10 * z)
        c.setShadow(offset: .zero, blur: 3, color: CGColor(gray: 0, alpha: 0.4)); c.setFillColor(.white); c.fillEllipse(in: r); c.setShadow(offset: .zero, blur: 0, color: nil)
        c.setStrokeColor(NSColor.coral.cgColor); c.setLineWidth(1.5 * z); c.strokeEllipse(in: r.insetBy(dx: z, dy: z))
    }

    // MARK: 滑鼠

    private func at(_ e: NSEvent) -> CGPoint { ink.convert(e.locationInWindow, from: nil) }
    private var slack: CGFloat { 6 / zoom }
    private func knob(_ ps: [CGPoint], _ p: CGPoint) -> Int? { ps.enumerated().map { ($0, hypot($1.x - p.x, $1.y - p.y)) }.filter { $0.1 < 11 / zoom }.min { $0.1 < $1.1 }?.0 }
    private func under(_ p: CGPoint) -> Mark? { desk.page.marks.last { $0.hit(p, slack: slack) } }
    private var chosen: Mark? { desk.page.marks.first { $0.id == desk.chosen } }
    /// 拿著畫圖工具時，碰到既有標註的線就是要移動它；手畫的筆不這樣，才不會一筆畫不下去
    private func movable(_ p: CGPoint) -> Mark? {
        if let c = chosen, c.hit(p, slack: slack) { return c }
        if desk.tool == .pick { return under(p) }
        guard ![.pen, .marker, .mosaic, .crop].contains(desk.tool), let m = under(p), m.tool != .mosaic, m.tool != .pen, m.tool != .marker else { return nil }; return m
    }

    override func mouseDown(with e: NSEvent) {
        let p = at(e); start = p; moved = false
        if editor != nil { endText(); if desk.tool == .text { desk.chosen = nil; return } }
        window?.makeFirstResponder(self)
        if let c = cropping { grab = knob(VeilView.knobs(c), p).map { .crop($0, c) } ?? (c.contains(p) && c != desk.full ? .cropMove(c) : .cropNew); return }
        if let c = chosen, let k = knob(c.knobs, p) { grab = .knob(k, c); return }
        if let m = movable(p) {
            if e.clickCount == 2, m.tool == .text { type(m); return }
            desk.choose(m); grab = .move(m); return
        }
        desk.chosen = nil
        switch desk.tool {
        case .pick, .crop: return
        case .text: var m = Mark(.text, [CGPoint(x: p.x - 6, y: p.y - 14)], desk.color, desk.size, desk.fill); m.text = ""; type(m)
        case .number:
            var m = Mark(.number, [p], desk.color, desk.size, false); m.number = (desk.page.marks.filter { $0.tool == .number }.map(\.number).max() ?? 0) + 1
            desk.keep(); desk.page.marks.append(m); newborn = m.id; grab = .move(m)
        default: live = Mark(desk.tool, desk.tool == .pen || desk.tool == .marker ? [p] : [p, p], desk.tool == .marker && desk.color == Mark.colors[0] ? Mark.colors[2] : desk.color, desk.size, desk.tool.fills && desk.fill); grab = .draw
        }
    }
    override func mouseDragged(with e: NSEvent) {
        let raw = at(e), shift = e.modifierFlags.contains(.shift); guard let g = grab else { return }
        if !moved, hypot(raw.x - start.x, raw.y - start.y) < 2 / zoom { return }
        let first = !moved; moved = true; let d = CGPoint(x: raw.x - start.x, y: raw.y - start.y)
        switch g {
        case .draw:
            guard var m = live else { return }; let old = m.area
            if m.tool == .pen || m.tool == .marker {
                if shift { m.pts = [start, abs(d.x) > abs(d.y) ? CGPoint(x: raw.x, y: start.y) : CGPoint(x: start.x, y: raw.y)] } else if let l = m.pts.last, hypot(l.x - raw.x, l.y - raw.y) > 1.2 / zoom { m.pts.append(raw) }
            } else { m.pts[1] = shift ? straight(m.tool, start, raw) : raw }
            live = m; if m.tool == .marker { photo.setNeedsDisplay(old.union(m.area)) } else { redraw(old.union(m.area)) }
        case .move(let o): if first, newborn != o.id { desk.keep() }; change(o) { $0.shift(d) }
        case .knob(let k, let o): if first { desk.keep() }; change(o) { $0.drag(knob: k, to: shift && (o.tool == .line || o.tool == .arrow) ? straight(o.tool, o.pts[1 - k], raw) : raw, from: o.rect) }
        case .crop(let k, let r): cropping = VeilView.stretch(r, k, to: raw).intersection(desk.full); redraw()
        case .cropMove(let r): var q = r.offsetBy(dx: d.x, dy: d.y); q.origin.x = min(max(0, q.minX), desk.full.maxX - q.width); q.origin.y = min(max(0, q.minY), desk.full.maxY - q.height); cropping = q; redraw()
        case .cropNew: cropping = CGRect(x: min(start.x, raw.x), y: min(start.y, raw.y), width: abs(d.x), height: abs(d.y)).intersection(desk.full); redraw()
        }
        autoscroll(with: e)
    }
    private func straight(_ t: Tool, _ a: CGPoint, _ b: CGPoint) -> CGPoint {
        let d = CGPoint(x: b.x - a.x, y: b.y - a.y)
        if t == .line || t == .arrow { let n = hypot(d.x, d.y), q = (atan2(d.y, d.x) / (.pi / 4)).rounded() * .pi / 4; return CGPoint(x: a.x + n * cos(q), y: a.y + n * sin(q)) }
        let m = max(abs(d.x), abs(d.y)); return CGPoint(x: a.x + (d.x < 0 ? -m : m), y: a.y + (d.y < 0 ? -m : m))
    }
    private func change(_ o: Mark, _ f: (inout Mark) -> Void) { guard let i = desk.page.marks.firstIndex(where: { $0.id == o.id }) else { return }; var m = o; f(&m); m.color = desk.page.marks[i].color; desk.page.marks[i] = m }
    override func mouseUp(with e: NSEvent) {
        if case .draw = grab, let m = live {
            let small = m.rect.width < 4 && m.rect.height < 4; live = nil
            if m.tool == .pen || m.tool == .marker || !small { desk.keep(); desk.page.marks.append(m); if m.tool != .pen, m.tool != .marker { desk.choose(m) } }
        }
        grab = nil; newborn = nil; redraw(); cursor(at(e))
    }
    override func mouseMoved(with e: NSEvent) { cursor(at(e)) }
    override func cursorUpdate(with e: NSEvent) { cursor(at(e)) }
    private func cursor(_ p: CGPoint) {
        let pos: [NSCursor.FrameResizePosition] = [.topLeft, .top, .topRight, .right, .bottomRight, .bottom, .bottomLeft, .left]
        if let c = cropping { if let k = knob(VeilView.knobs(c), p) { NSCursor.frameResize(position: pos[k], directions: .all).set() } else { (c.contains(p) && c != desk.full ? NSCursor.openHand : .crosshair).set() }; return }
        if let c = chosen, let k = knob(c.knobs, p) { (c.knobs.count == 8 ? NSCursor.frameResize(position: pos[k], directions: .all) : .crosshair).set(); return }
        if movable(p) != nil { NSCursor.openHand.set(); return }
        switch desk.tool { case .pick: NSCursor.arrow.set(); case .text: NSCursor.iBeam.set(); default: NSCursor.crosshair.set() }
    }

    // MARK: 打字

    private func type(_ m: Mark) {
        editing = m; desk.chosen = nil; redraw()
        let t = NSTextView(frame: CGRect(x: 0, y: 0, width: 40, height: 20)); t.isRichText = false; t.drawsBackground = false; t.isHorizontallyResizable = true; t.isVerticallyResizable = true
        t.textContainerInset = NSSize(width: 6, height: 3); t.textContainer?.lineFragmentPadding = 0; t.textContainer?.widthTracksTextView = false; t.textContainer?.size = NSSize(width: 1e5, height: 1e5); t.maxSize = NSSize(width: 1e5, height: 1e5)
        t.allowsUndo = true; t.isAutomaticQuoteSubstitutionEnabled = false; t.isAutomaticDashSubstitutionEnabled = false; t.delegate = self; t.string = m.text; t.wantsLayer = true; t.layer?.cornerRadius = 6
        ink.addSubview(t); editor = t; restyle(); window?.makeFirstResponder(t); t.selectAll(nil); textDidChange(Notification(name: NSText.didChangeNotification))
    }
    func restyle() {
        guard let t = editor, var m = editing else { return }
        m.color = desk.color; m.size = desk.size; m.fill = desk.fill; editing = m; let a = NSMutableAttributedString(string: "字", attributes: nil); a.setAttributedString(NSAttributedString(string: "字", attributes: { var k = m; k.text = "字"; return k.words.attributes(at: 0, effectiveRange: nil) }()))
        let at = a.attributes(at: 0, effectiveRange: nil); t.font = m.font; t.textColor = at[.foregroundColor] as? NSColor; t.insertionPointColor = m.fill ? .white : m.color; t.typingAttributes = at
        t.layer?.backgroundColor = m.fill ? m.color.cgColor : nil; t.layer?.borderColor = NSColor.coral.withAlphaComponent(0.7).cgColor; t.layer?.borderWidth = 1 / zoom; textDidChange(Notification(name: NSText.didChangeNotification))
    }
    func textDidChange(_ n: Notification) {
        guard let t = editor, let m = editing, let c = t.textContainer, let l = t.layoutManager else { return }
        l.ensureLayout(for: c); let u = l.usedRect(for: c); t.frame = CGRect(x: m.pts[0].x, y: m.pts[0].y, width: max(u.width, 10) + 14, height: max(u.height, m.font.boundingRectForFont.height * 0.9) + 6)
    }
    func textView(_ t: NSTextView, doCommandBy s: Selector) -> Bool {
        if s == #selector(cancelOperation) { endText(); return true }
        if s == #selector(insertNewline), NSApp.currentEvent?.modifierFlags.contains(.command) == true { endText(); return true }
        return false
    }
    func endText() {
        guard let t = editor, var m = editing else { return }
        editor = nil; editing = nil; m.text = t.string.trimmingCharacters(in: .whitespacesAndNewlines); t.removeFromSuperview(); window?.makeFirstResponder(self)
        let i = desk.page.marks.firstIndex { $0.id == m.id }
        if m.text.isEmpty { if let i { desk.keep(); desk.page.marks.remove(at: i) } }
        else if let i { if desk.page.marks[i] != m { desk.keep(); desk.page.marks[i] = m } } else { desk.keep(); desk.page.marks.append(m) }
        redraw()
    }

    // MARK: 選單

    @objc func undo(_ s: Any?) { if let editor { editor.undoManager?.undo() } else { desk.undo() } }
    @objc func redo(_ s: Any?) { if let editor { editor.undoManager?.redo() } else { desk.redo() } }
    @objc func copy(_ s: Any?) { onCopy?() }
    @objc func duplicate(_ s: Any?) { guard var m = chosen else { return }; m.id = UUID(); m.shift(CGPoint(x: 14, y: 14)); desk.keep(); desk.page.marks.append(m); desk.choose(m) }
    var onCopy: (() -> Void)?

    // MARK: 鍵盤

    override func keyDown(with e: NSEvent) {
        let k = Int(e.keyCode), big: CGFloat = e.modifierFlags.contains(.shift) ? 10 : 1
        switch k {
        case kVK_Delete, kVK_ForwardDelete: desk.delete()
        case kVK_Escape: if cropping != nil { cancelCrop() } else if desk.chosen != nil { desk.chosen = nil } else { window?.performClose(nil) }
        case kVK_Return, kVK_ANSI_KeypadEnter: if cropping != nil { desk.tool = .pick }
        case kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow:
            guard let c = chosen else { super.keyDown(with: e); return }
            if !e.isARepeat { desk.keep() }; let d = [kVK_LeftArrow: (-big, 0), kVK_RightArrow: (big, 0), kVK_UpArrow: (0, -big), kVK_DownArrow: (0, big)][k]!; change(c) { $0.shift(CGPoint(x: d.0, y: d.1)) }
        default:
            guard e.modifierFlags.intersection([.command, .control, .option]).isEmpty, let c = e.charactersIgnoringModifiers?.lowercased() else { super.keyDown(with: e); return }
            if c == "f" { desk.chosen = nil; desk.tool = .box; desk.fill = true; return }
            if c == "`" { desk.size = min(4, desk.size + 1); return }; if c == "+" || c == "=" { desk.size = max(0, desk.size - 1); return }
            guard let t = Tool.allCases.first(where: { $0.key == c }) else { super.keyDown(with: e); return }
            if t == .box, desk.tool != .box || desk.fill { desk.chosen = nil; desk.fill = false }; desk.tool = t
        }
    }
}

/// 底圖
private final class Photo: NSView {
    let desk: Desk; weak var canvas: Canvas?
    init(_ d: Desk) { desk = d; super.init(frame: .zero) }
    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func draw(_ dirty: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        let s = desk.item.scale, px = CGRect(x: dirty.minX * s, y: dirty.minY * s, width: dirty.width * s, height: dirty.height * s).insetBy(dx: -2, dy: -2).integral.intersection(CGRect(x: 0, y: 0, width: desk.base.width, height: desk.base.height))
        guard !px.isEmpty, let part = desk.base.cropping(to: px) else { return }   // 只畫看得到的那塊
        let r = CGRect(x: px.minX / s, y: px.minY / s, width: px.width / s, height: px.height / s)
        c.saveGState(); c.interpolationQuality = .high; c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1); c.draw(part, in: CGRect(origin: .zero, size: r.size)); c.restoreGState()
        for m in canvas?.glows ?? [] where m.area.intersects(dirty) { m.draw(c) { _ in nil } }
    }
}
/// 標註
private final class Ink: NSView {
    weak var canvas: Canvas?
    override var isFlipped: Bool { true }
    override func draw(_ dirty: NSRect) { if let c = NSGraphicsContext.current?.cgContext { canvas?.paint(c, dirty) } }
}
