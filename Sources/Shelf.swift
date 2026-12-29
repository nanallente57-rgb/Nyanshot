import AppKit
import Carbon.HIToolbox

/// 截完之後角落的縮圖卡片（便利貼貓，樣子在 Note.swift）：滑過去有拷貝、儲存、標註、釘住，也能直接拖出去。
@MainActor final class Shelf {
    static let shared = Shelf()
    private(set) var cards: [Card] = []
    private(set) var closed: [Item] = []
    static var right: Bool { Prefs.on("right") }

    func add(_ t: Item) { put(Card(t)) }
    func put(_ c: Card) {
        cards.append(c); arrange(new: c); c.orderFrontRegardless(); c.hello()
        let n = Prefs.d.integer(forKey: "auto"); guard n > 0 else { return }   // 放久了自己收起來；滑鼠還在上面就再等等
        Task { [weak self, weak c] in try? await Task.sleep(for: .seconds(n)); while let c, c.held || c.busy != nil { try? await Task.sleep(for: .seconds(1)) }; if let c, c.isVisible { self?.shut(c) } }
    }
    func arrange(new: Card? = nil) {
        for s in NSScreen.screens {
            var y = s.visibleFrame.minY + 16
            for c in cards.reversed() where c.item.home.id == s.id {
                let to = NSPoint(x: Self.right ? s.visibleFrame.maxX - 16 - c.frame.width : s.visibleFrame.minX + 16, y: y); y += c.frame.height + 4
                if y > s.visibleFrame.maxY, c !== cards.last { shut(c); continue }   // 疊滿了，最舊的收起來
                if c === new {
                    c.setFrameOrigin(NSPoint(x: to.x + (Self.right ? 60 : -60), y: to.y)); c.alphaValue = 0
                }
                NSAnimationContext.runAnimationGroup { $0.duration = 0.28; $0.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
                    c.animator().setFrame(CGRect(origin: to, size: c.frame.size), display: true); c.animator().alphaValue = 1 }
            }
        }
    }
    func shut(_ c: Card, keep: Bool = true) {
        guard let i = cards.firstIndex(where: { $0 === c }) else { return }
        cards.remove(at: i)
        if keep { let t = c.item; _ = t.file; t.rest(); closed.append(t); if closed.count > 12 { closed.removeFirst() } }
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.2; c.animator().alphaValue = 0; c.animator().setFrame(c.frame.offsetBy(dx: Self.right ? 50 : -50, dy: 0), display: true) }) { MainActor.assumeIsolated { c.orderOut(nil) } }
        arrange()
    }
    func shutAll() { cards.forEach { shut($0) } }
    func card(of t: Item) -> Card? { cards.first { $0.item === t } }
    /// 檔案已經清掉的，不能再找回
    func forget(_ gone: (Item) -> Bool) { closed.removeAll(where: gone) }
    func reopen() { guard let t = closed.popLast() else { return }; t.wake(); t.home = .underMouse; add(t) }
}

@MainActor final class Card: Ghost {
    let item: Item
    static let wide: CGFloat = 220
    /// 寬度固定，高度照截圖的比例；太扁的至少留一排按鈕的高度，太長的到半個螢幕為止，剛好疊得下兩張
    static let low: CGFloat = 40
    static func tall(_ s: NSScreen) -> CGFloat { min(460, (s.visibleFrame.height - 24) / 2 - Note.edge - Note.strip - Note.ear).rounded(.down) }
    init(_ t: Item) {
        item = t
        let r = t.thumb.map { CGFloat($0.height) / CGFloat($0.width) } ?? 0.6
        super.init(CGRect(x: 0, y: 0, width: Self.wide, height: min(max((Self.wide - Note.edge * 2) * r, Self.low), Self.tall(t.home)).rounded() + Note.edge + Note.strip + Note.ear), level: .statusBar)
        hasShadow = true; collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        contentView = CardView(self)
    }
    var held = false
    func fresh() { (contentView as? CardView)?.fresh() }
    func hello() { (contentView as? CardView)?.hello() }
    func speak() { (contentView as? CardView)?.speak() }
    var busy: String? { didSet { (contentView as? CardView)?.wait(busy) } }

    let born = CACurrentMediaTime()
    func act(_ a: Act_) {
        guard Shelf.shared.card(of: item) === self else { return }   // 正在收起來的不再理，免得點兩下開出兩個
        switch a {
        case .copy: item.copy(); Shelf.shared.shut(self)
        case .save: if NSEvent.modifierFlags.contains(.option) { item.saveAs() } else if item.save() != nil { Shelf.shared.shut(self) }
        case .saveAs: item.saveAs()
        case .edit: if item.kind == .image { Shelf.shared.shut(self, keep: false); item.wake(); Editor.open(item) } else if item.kind == .video { Shelf.shared.shut(self, keep: false); Trimmer.open(item) }
        case .pin: item.wake(); if let i = item.image { Pin.show(i, scale: item.scale, on: item.home, cat: item.cat) }; Shelf.shared.shut(self)
        case .gif:
            guard busy == nil else { return }; busy = T("rec.toGif")
            Task {
                do { let g = try await Movie.gif(from: item.file); g.home = item.home; busy = nil; Shelf.shared.add(g) } catch { busy = nil; App.shared.sorry(T("err.gif"), error.localizedDescription) }
            }
        case .shut: Shelf.shared.shut(self)
        case .all: Shelf.shared.shutAll()
        }
    }
    enum Act_: Int { case copy, save, saveAs, edit, pin, gif, shut, all }

    override func keyDown(with e: NSEvent) {
        if Int(e.keyCode) == kVK_Escape { act(.shut); return }
        guard e.modifierFlags.contains(.command) else { return }
        switch e.charactersIgnoringModifiers { case "c": act(.copy); case "s": act(.save); case "e": act(.edit); case "w": act(.shut); default: break }
    }
    override func performKeyEquivalent(with e: NSEvent) -> Bool { if e.modifierFlags.contains(.command), "csew".contains(e.charactersIgnoringModifiers ?? "-") { keyDown(with: e); return true }; return false }
}

final class CardView: NSView, NSDraggingSource {
    unowned let card: Card
    private let pic = CALayer(), paper = CAShapeLayer(), hood = NSView(), note = NSTextField(labelWithString: ""), spin = NSProgressIndicator()
    private var eye: CAShapeLayer!, top: CGFloat = 0
    private var down: NSPoint?, slide: CGFloat = 0, pen: Knob?
    private var item: Item { card.item }

    init(_ c: Card) {
        card = c; super.init(frame: CGRect(origin: .zero, size: c.frame.size))
        wantsLayer = true
        top = bounds.height - Note.ear; let box = CGRect(x: Note.edge, y: Note.edge, width: bounds.width - Note.edge * 2, height: top - Note.strip - Note.edge), soft = Note.round - Note.edge
        paper.path = Note.outline(bounds.width, top); paper.fillColor = c.item.cat.paper; layer!.addSublayer(paper)
        pic.frame = box; pic.cornerRadius = soft; pic.cornerCurve = .continuous; pic.masksToBounds = true; pic.contentsGravity = .resizeAspectFill; pic.backgroundColor = CGColor(gray: 0.93, alpha: 1); pic.borderWidth = 0.5; pic.borderColor = CGColor(gray: 0, alpha: 0.1); layer!.addSublayer(pic)
        hood.frame = box; hood.wantsLayer = true; hood.layer!.cornerRadius = soft; hood.layer!.cornerCurve = .continuous; hood.layer!.backgroundColor = CGColor(gray: 0, alpha: 0.5); hood.alphaValue = 0; addSubview(hood)
        let (cat, right) = Note.face(top, c.item.cat); eye = right; cat.zPosition = 1; layer!.addSublayer(cat)
        // 圖比卡片還長：只露出上面，底下淡掉，看得出還有
        let shape = c.item.thumb.map { CGFloat($0.height) / CGFloat($0.width) } ?? 0.6, long = c.item.image.map { CGFloat($0.height) / CGFloat($0.width) } ?? shape
        if shape * box.width < box.height - 1 { pic.contentsGravity = .resizeAspect; pic.backgroundColor = nil }
        if long * box.width > box.height + 1 {
            pic.contentsGravity = .resize; let part = min(1, box.height / (shape * box.width)); pic.contentsRect = CGRect(x: 0, y: 1 - part, width: 1, height: part)   // 原點在左下，所以從上面往下取
            let f = CAGradientLayer(); f.frame = CGRect(x: 0, y: 0, width: box.width, height: 26); f.colors = [CGColor(gray: 1, alpha: 0.95), CGColor(gray: 1, alpha: 0)]; f.startPoint = CGPoint(x: 0.5, y: 0); f.endPoint = CGPoint(x: 0.5, y: 1); pic.addSublayer(f)
        }
        buttons(c)
        note.font = .monospacedDigitSystemFont(ofSize: 10, weight: .medium); note.textColor = NSColor(cgColor: c.item.cat.words); addSubview(note)
        spin.style = .spinning; spin.controlSize = .small; spin.isDisplayedWhenStopped = false; spin.frame = CGRect(x: box.midX - 8, y: box.midY - 8, width: 16, height: 16); addSubview(spin)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self))
        fresh()
    }
    required init?(coder: NSCoder) { nil }

    func speak() { hood.subviews.forEach { $0.removeFromSuperview() }; buttons(card) }
    private func buttons(_ c: Card) {
        let b = hood.bounds, mid = b.midY, m = b.midX, video = c.item.kind == .video, image = c.item.kind == .image
        func put(_ t: String? = nil, _ symbol: String? = nil, _ tip: String? = nil, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ a: Card.Act_) { let k = Knob(text: t, symbol: symbol, tip: tip, at: CGRect(x: x, y: y, width: w, height: h)) { [unowned c] in c.act(a) }; k.tint = c.item.cat.collar; hood.addSubview(k); if a == .edit { pen = k } }
        if b.height < 92 {   // 扁的：排成一排
            var row: [(String?, String?, String?, CGFloat, Card.Act_)] = [(nil, "xmark", T("card.close"), 22, .shut), (T("copy"), nil, nil, 50, .copy), (T("save"), nil, nil, 50, .save)]
            if image { row += [(nil, "pencil", T("annotate"), 22, .edit), (nil, "pin.fill", T("pin"), 22, .pin)] }
            if video { row += [(nil, "scissors", T("trim"), 22, .edit), ("GIF", nil, nil, 36, .gif)] }
            var x = (m - (row.reduce(0) { $0 + $1.3 } + 5 * CGFloat(row.count - 1)) / 2).rounded(); for r in row { put(r.0, r.1, r.2, x, (mid - 11).rounded(), r.3, 22, r.4); x += r.3 + 5 }
            return
        }
        put(T("copy"), nil, nil, m - 34, mid + 3, 68, 26, .copy); put(T("save"), nil, nil, m - 34, mid - 29, 68, 26, .save)
        put(nil, "xmark", T("card.close"), 9, b.maxY - 33, 24, 24, .shut)
        if image { put(nil, "pin.fill", T("pin"), b.maxX - 33, b.maxY - 33, 24, 24, .pin); put(nil, "pencil", T("annotate"), 9, 9, 24, 24, .edit) }
        if video { put(nil, "scissors", T("trim"), 9, 9, 24, 24, .edit); put("GIF", nil, nil, b.maxX - 47, 9, 38, 24, .gif) }
    }
    func fresh() {
        pic.contents = item.thumb
        say(item.kind == .video ? "▶ \(Int(item.seconds) / 60):" + String(format: "%02d", Int(item.seconds.rounded()) % 60) : item.kind == .gif ? "GIF" : item.image.map { "\(Int((CGFloat($0.width) / item.scale).rounded())) × \(Int((CGFloat($0.height) / item.scale).rounded()))" } ?? "")
    }
    /// 寫在貓右邊
    private func say(_ s: String) { note.stringValue = s; note.sizeToFit(); note.setFrameOrigin(NSPoint(x: bounds.width - note.frame.width - 11, y: top - (Note.strip + 1) / 2 - note.frame.height / 2)) }
    /// 剛出現時眨一下
    func hello() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in self?.wink(true); DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { if self?.hood.alphaValue == 0 { self?.wink(false) } } } }
    private func wink(_ on: Bool) { Note.wink(eye, on) }
    func wait(_ s: String?) {
        if let s { say(s); spin.startAnimation(nil); hood.animator().alphaValue = 0 } else { spin.stopAnimation(nil); fresh() }
        pic.opacity = s == nil ? 1 : 0.45
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? { let h = super.hitTest(p); return h == nil || h is Knob ? h : self }
    override func mouseEntered(with e: NSEvent) { guard card.busy == nil else { return }; fade(1); pen?.lit = blank(e) }
    override func mouseMoved(with e: NSEvent) { pen?.lit = blank(e) }
    override func mouseExited(with e: NSEvent) { fade(0); pen?.lit = false }
    /// 圖上沒有按鈕的地方；按鈕旁邊留 4 點，按偏了不算
    private func blank(_ e: NSEvent) -> Bool {
        let p = convert(e.locationInWindow, from: nil), q = hood.convert(p, from: self)
        return pen != nil && card.busy == nil && pic.frame.contains(p) && !hood.subviews.contains { $0.frame.insetBy(dx: -4, dy: -4).contains(q) }
    }
    private func fade(_ a: CGFloat) { NSAnimationContext.runAnimationGroup { $0.duration = 0.12; hood.animator().alphaValue = a }; wink(a > 0); card.held = a > 0 }

    override func mouseDown(with e: NSEvent) { down = e.locationInWindow; card.makeKey(); if e.clickCount == 2, item.kind == .gif { down = nil; card.act(.copy) } }
    /// 點圖的空白處就編輯（影片是剪頭尾）。卡片剛滑出來時不算，可能是本來就要點那個角落
    override func mouseUp(with e: NSEvent) { if down != nil, blank(e), CACurrentMediaTime() - card.born > 0.4 { card.act(.edit) }; down = nil }
    override func mouseDragged(with e: NSEvent) {
        guard let d = down, hypot(e.locationInWindow.x - d.x, e.locationInWindow.y - d.y) > 4, card.busy == nil else { return }
        down = nil; hood.alphaValue = 0
        let i = NSDraggingItem(pasteboardWriter: item.file as NSURL), z = item.thumb.map { CGSize(width: $0.width, height: $0.height) } ?? CGSize(width: 4, height: 3)
        let k = min(150 / z.width, 180 / z.height), at = convert(e.locationInWindow, from: nil)
        i.setDraggingFrame(CGRect(x: at.x - z.width * k / 2, y: at.y - z.height * k / 2, width: z.width * k, height: z.height * k), contents: item.thumb.map { NSImage(cgImage: $0, size: z) })
        beginDraggingSession(with: [i], event: e, source: self); card.alphaValue = 0.35
    }
    func draggingSession(_ s: NSDraggingSession, sourceOperationMaskFor c: NSDraggingContext) -> NSDragOperation { c == .outsideApplication ? .copy : [] }
    func draggingSession(_ s: NSDraggingSession, endedAt p: NSPoint, operation o: NSDragOperation) {
        if o.isEmpty || !Prefs.on("dragShut") || NSEvent.modifierFlags.contains(.option) { card.alphaValue = 1 } else { Shelf.shared.shut(card) }
    }
    /// 兩指往螢幕邊緣掃：收起來
    override func scrollWheel(with e: NSEvent) {
        guard e.hasPreciseScrollingDeltas, e.momentumPhase.isEmpty else { return }
        if e.phase == .began { slide = 0 }
        slide += e.isDirectionInvertedFromDevice ? e.scrollingDeltaX : -e.scrollingDeltaX
        if Shelf.right ? slide > 45 : slide < -45 { slide = 0; card.act(.shut) }
    }
    override func menu(for e: NSEvent) -> NSMenu? {
        let m = NSMenu()
        func add(_ s: String, _ a: Card.Act_) { let i = m.addItem(withTitle: s, action: #selector(pick), keyEquivalent: ""); i.target = self; i.tag = a.rawValue }
        add(T("copy"), .copy); add(T("save"), .save); add(T("saveAs"), .saveAs)
        if item.kind == .image { m.addItem(.separator()); add(T("annotate"), .edit); add(T("pin"), .pin) }
        if item.kind == .video { m.addItem(.separator()); add(T("trim"), .edit); add(T("card.toGif"), .gif) }
        m.addItem(.separator()); add(T("card.close"), .shut); if Shelf.shared.cards.count > 1 { add(T("card.closeAll"), .all) }
        return m
    }
    @objc private func pick(_ i: NSMenuItem) { if let a = Card.Act_(rawValue: i.tag) { card.act(a) } }
}

/// 卡片和釘圖上的小按鈕
final class Knob: NSView {
    private let act: () -> Void, face = CALayer()
    private var strong: Bool, over = false
    /// 點旁邊的圖也會做同一件事的時候，跟著亮
    var lit = false { didSet { if lit != oldValue { tone() } } }
    /// 亮起來的顏色：有貓的地方跟著項圈
    var tint = NSColor.coral.cgColor { didSet { tone() } }
    private func tone() { layer!.backgroundColor = over || lit ? tint : CGColor(gray: strong ? 1 : 0.08, alpha: strong ? 0.95 : 0.62) }
    init(text: String? = nil, symbol: String? = nil, tip: String? = nil, at r: CGRect, _ a: @escaping () -> Void) {
        act = a; strong = text != nil; super.init(frame: r); wantsLayer = true
        layer!.cornerRadius = r.height / 2; layer!.backgroundColor = CGColor(gray: strong ? 1 : 0.08, alpha: strong ? 0.95 : 0.62); toolTip = tip
        if let text {
            let l = NSTextField(labelWithString: text); l.font = .systemFont(ofSize: 12, weight: .semibold); l.textColor = NSColor(white: 0.12, alpha: 1); l.sizeToFit()
            l.setFrameOrigin(NSPoint(x: (r.width - l.frame.width) / 2, y: (r.height - l.frame.height) / 2)); addSubview(l)
        } else if let symbol {
            let i = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: tip)!.withSymbolConfiguration(.init(pointSize: 11, weight: .bold))!); i.contentTintColor = .white; i.frame = bounds; addSubview(i)
        }
        setAccessibilityRole(.button); setAccessibilityLabel(text ?? tip)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { nil }
    override func hitTest(_ p: NSPoint) -> NSView? { frame.contains(p) && (superview?.alphaValue ?? 1) > 0.3 ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func accessibilityPerformPress() -> Bool { act(); return true }
    override func mouseEntered(with e: NSEvent) { over = true; tone() }
    override func mouseExited(with e: NSEvent) { over = false; tone() }
    override func mouseDown(with e: NSEvent) { layer!.opacity = 0.7 }
    override func mouseUp(with e: NSEvent) { layer!.opacity = 1; if bounds.contains(convert(e.locationInWindow, from: nil)) { act() } }
}
