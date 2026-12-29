import AppKit
import SwiftUI
import Carbon.HIToolbox

/// 框選。area：放開就拍；window：點哪個拍哪個；其他的框好還能調，下面有控制列。
@MainActor final class Picker {
    static let shared = Picker()
    enum Kind { case area, window, all, scroll, timer, record }

    private(set) var kind: Kind?
    private(set) var pointing = false                 // 正在挑視窗
    private var veils: [Veil] = [], bar: Bar?
    private(set) var held = false                     // 框已經定了，正在拍（滑鼠穿過去）
    var onArea: (Kind, CGRect, NSScreen, CGImage?) -> Void = { _, _, _, _ in }
    var onWindow: (CGWindowID, NSScreen) -> Void = { _, _ in }
    let model = BarModel()
    private(set) var windows: [Shooter.Win] = []

    /// 視窗先建好放著，按下快速鍵只要叫出來
    func prepare() {
        veils.forEach { $0.orderOut(nil) }
        veils = NSScreen.screens.map(Veil.init)
    }

    func begin(_ k: Kind) {
        if kind != nil { cancel(); return }
        guard App.shared.allowed() else { return }
        kind = k; held = false; pointing = k == .window; windows = Shooter.windows()
        if veils.map(\.host.frame) != NSScreen.screens.map(\.frame) { prepare() }
        if Prefs.on("freeze"), k != .scroll, k != .record {
            // 先把畫面定住再蓋上去，打開的選單也截得到
            Task {
                Shooter.shared.warm()
                for v in veils { v.view.frozen = try? await Shooter.shared.area(CGRect(origin: .zero, size: v.host.frame.size), v.host) }
                if kind != nil { show() }
            }
        } else { show() }
    }

    private func show() {
        for v in veils { v.view.reset(); v.ignoresMouseEvents = false; v.alphaValue = 1; v.orderFrontRegardless() }
        let v = veils.first { $0.host.id == NSScreen.underMouse.id } ?? veils.first
        v?.makeKey(); v?.makeFirstResponder(v?.view); v?.view.track(); v?.view.aim()
        #if SELFTEST
        #endif
        // 剛叫出來的一瞬間系統還不收我們的游標；AppKit 又以為已經換好了，所以稍後先換回箭頭再換一次
        for t in [0.03, 0.1, 0.25] { DispatchQueue.main.asyncAfter(deadline: .now() + t) { if let v, v.isVisible, v.isKeyWindow { NSCursor.arrow.set(); v.view.aim() } } }
        Safety.shared.begin { [weak self] in self?.lost(at: $0) }
        Shooter.shared.warm()
        if kind == .all, let v {
            let b = CGRect(origin: .zero, size: v.host.frame.size)
            v.view.choose(Prefs.lastRect(v.host) ?? b.insetBy(dx: b.width * 0.25, dy: b.height * 0.25))
        }
    }

    func cancel() { finish(); kind = nil }
    #if SELFTEST
    func pretend(_ k: Kind?) { kind = k }   // 只拿來畫圖
    #endif
    /// 有人按了滑鼠，可是我們沒收到：照原本會發生的事補做一次，拖拉就一路跟到放開
    private func lost(at p: NSPoint) {
        guard kind != nil, !held, let v = veils.first(where: { NSMouseInRect(p, $0.host.frame, false) })?.view, bar?.frame.contains(p) != true || bar?.isVisible != true else { return }
        func ev(_ t: NSEvent.EventType, _ p: NSPoint) -> NSEvent { NSEvent.mouseEvent(with: t, location: v.window!.convertPoint(fromScreen: p), modifierFlags: NSEvent.modifierFlags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: v.window!.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
        v.mouseMoved(with: ev(.mouseMoved, p)); v.mouseDown(with: ev(.leftMouseDown, p)); guard kind != nil else { return }
        Safety.shared.follow { [weak self] q, down in guard self?.kind != nil else { return }; if down { v.mouseDragged(with: ev(.leftMouseDragged, q)) } else { v.mouseUp(with: ev(.leftMouseUp, q)) } }
    }
    private func finish() {
        Safety.shared.end()
        bar?.orderOut(nil); bar = nil; held = false; pointing = false
        for v in veils { v.orderOut(nil); v.alphaValue = 1; v.view.reset(); v.view.frozen = nil }
        NSCursor.arrow.set()
    }

    // MARK: 選取框和控制列回報到這裡

    var adjustable: Bool { switch kind { case .all, .scroll, .timer, .record: !pointing; default: false } }

    func toggleWindows() {
        pointing.toggle(); bar?.orderOut(nil); veils.forEach { $0.view.reset() }
        if pointing { windows = Shooter.windows() }
        veils.first { $0.isKeyWindow }?.view.track()
    }

    func picked(window w: Shooter.Win, on screen: NSScreen, view: VeilView) {
        if kind == .record || kind == .scroll || kind == .timer {   // 這幾種把框貼齊視窗就好
            pointing = false; let o = CGDisplayBounds(screen.id).origin
            view.choose(w.frame.offsetBy(dx: -o.x, dy: -o.y).intersection(view.bounds)); return
        }
        finish(); kind = nil; onWindow(w.id, screen)
    }
    func picked(_ r: CGRect, on screen: NSScreen, view: VeilView) {
        guard let k = kind else { return }
        Prefs.remember(r, screen); let ice = view.frozen
        if k == .scroll || k == .record || k == .timer { hold(r, view) } else { finish(); kind = nil }
        onArea(k, r, screen, ice.flatMap { i in let s = CGFloat(i.width) / screen.frame.width; return i.cropping(to: r.applying(CGAffineTransform(scaleX: s, y: s)).integral) })
    }
    func others(than view: VeilView) { veils.forEach { if $0.view !== view { $0.view.reset() } } }

    /// 開始長截圖／錄影：框留著當邊界，滑鼠可以操作底下的東西
    private func hold(_ r: CGRect, _ view: VeilView) {
        held = true; bar?.orderOut(nil); bar = nil; Safety.shared.end()
        for v in veils { if v.view === view { v.ignoresMouseEvents = true; v.view.live(r) } else { v.orderOut(nil) } }
        NSCursor.arrow.set()
    }
    func release() { finish(); kind = nil }
    /// 長截圖問權限時，外面變暗的那一層先收起來
    func veil(_ y: Bool) { for v in veils { v.alphaValue = y ? 1 : 0 } }
    /// 框定住之後按 esc：倒數就取消，長截圖交給它自己決定，錄影不理
    func escape() { if Timing.shared.running { Timing.shared.stop(); release() } else if Scroller.shared.running { Scroller.shared.escape() } }

    func moved(_ r: CGRect?, on view: VeilView, busy: Bool) {
        guard adjustable, let k = kind, let r else { bar?.orderOut(nil); return }
        model.size = r.size
        if busy { bar?.alphaValue = 0; return }
        if bar == nil { bar = Bar(model) }
        model.kind = k
        model.go = { [weak self, weak view] act in guard let self, let view, let host = view.window as? Veil else { return }; self.press(act, view, host.host) }
        bar?.place(under: r, on: view.host); bar?.alphaValue = 1; bar?.orderFrontRegardless(); if bar?.isKeyWindow == false { bar?.makeFirstResponder(nil) }
    }

    private func press(_ a: BarModel.Press, _ view: VeilView, _ screen: NSScreen) {
        switch a {
        case .close: cancel()
        case .full: view.choose(view.bounds); if kind == .all { picked(view.bounds, on: screen, view: view) }
        case .window: toggleWindows()
        case .turn(let k): kind = k; model.kind = k; view.choose(view.sel ?? view.bounds)
        case .resize(let s): if let r = view.sel { view.choose(CGRect(x: r.minX, y: r.minY, width: min(s.width, view.bounds.width), height: min(s.height, view.bounds.height))); view.window?.makeKey(); view.window?.makeFirstResponder(view) }
        case .start: if let r = view.sel { picked(r, on: screen, view: view) }
        }
    }
}

// MARK: - 蓋在螢幕上的那一層

final class Veil: Ghost {
    let host: NSScreen, view: VeilView
    init(_ s: NSScreen) {
        host = s; view = VeilView(frame: CGRect(origin: .zero, size: s.frame.size)); view.host = s
        super.init(s.frame); contentView = view; acceptsMouseMovedEvents = true; ignoresMouseEvents = false
    }
}

final class VeilView: NSView {
    var host: NSScreen!
    private(set) var sel: CGRect?
    var frozen: CGImage? { didSet { still() } }
    private let ice = CALayer(), shade = CAShapeLayer(), edge = CAShapeLayer(), rim = CAShapeLayer(), knobs = CAShapeLayer(), glow = CAShapeLayer(), chip = CALayer(), words = CATextLayer()
    private enum Grab { case draw(CGPoint), move(CGPoint, CGRect), size(Int, CGRect) }
    private var grab: Grab?, last = CGPoint.zero, space = false, hot: Shooter.Win?, dragged = false
    private var picker: Picker { .shared }

    override init(frame: NSRect) {
        super.init(frame: frame)
        let base = CALayer(); base.isGeometryFlipped = true; layer = base; wantsLayer = true
        let k = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        for l in [ice, shade, glow, rim, edge, knobs, chip] as [CALayer] { l.contentsScale = k; base.addSublayer(l) }
        shade.fillRule = .evenOdd
        edge.fillColor = nil; edge.strokeColor = .white; edge.lineWidth = 1
        rim.fillColor = nil; rim.strokeColor = CGColor(gray: 0, alpha: 0.35); rim.lineWidth = 3
        knobs.fillColor = .white; knobs.strokeColor = CGColor(gray: 0, alpha: 0.35); knobs.lineWidth = 0.5
        glow.fillColor = NSColor.coral.withAlphaComponent(0.28).cgColor; glow.strokeColor = NSColor.coral.cgColor; glow.lineWidth = 2
        chip.backgroundColor = CGColor(gray: 0.1, alpha: 0.82); chip.cornerRadius = 5; chip.addSublayer(words)
        words.fontSize = 11; words.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium); words.contentsScale = k; words.alignmentMode = .center
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func still(_ body: () -> Void = {}) {
        CATransaction.begin(); CATransaction.setDisableActions(true); body(); paint(); CATransaction.commit()
    }
    func reset() { sel = nil; grab = nil; hot = nil; space = false; isLive = false; still() }
    private var isLive = false
    func live(_ r: CGRect) { sel = r; isLive = true; still() }

    private func paint() {
        ice.frame = bounds; ice.contents = frozen
        let all = CGMutablePath(); all.addRect(bounds)
        if let r = sel {
            all.addRect(r); shade.path = all; shade.fillColor = CGColor(gray: 0, alpha: isLive ? 0.22 : 0.4)
            let o = isLive ? r.insetBy(dx: -1.5, dy: -1.5) : r.insetBy(dx: -0.5, dy: -0.5)
            edge.path = CGPath(rect: o, transform: nil); rim.path = edge.path; edge.lineWidth = isLive ? 2 : 1
        } else { shade.path = all; shade.fillColor = CGColor(gray: 0, alpha: 0.06); edge.path = nil; rim.path = nil }
        let k = CGMutablePath()
        if let r = sel, picker.adjustable, !isLive { for p in Self.knobs(r) { k.addEllipse(in: CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)) } }
        knobs.path = k
        glow.path = sel == nil ? hot.map { CGPath(roundedRect: flat($0.frame), cornerWidth: 10, cornerHeight: 10, transform: nil) } : nil
        if let r = sel, grab != nil { label("\(Int(r.width.rounded())) × \(Int(r.height.rounded()))", at: CGPoint(x: last.x + 12, y: last.y + 14)) }
        else { chip.isHidden = true }
    }
    private func label(_ s: String, at p: CGPoint) {
        let w = (s as NSString).size(withAttributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)]).width + 14
        words.string = s; words.frame = CGRect(x: 0, y: 3, width: w, height: 15)
        chip.frame = CGRect(x: min(p.x, bounds.maxX - w - 4), y: min(p.y, bounds.maxY - 25), width: w, height: 21); chip.isHidden = false
    }
    private func flat(_ r: CGRect) -> CGRect { let o = CGDisplayBounds(host.id).origin; return r.offsetBy(dx: -o.x, dy: -o.y) }
    static func knobs(_ r: CGRect) -> [CGPoint] {   // 左上起順時針
        [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.midY),
         CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.midX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.midY)]
    }
    /// 拖第 i 個點之後的框
    static func stretch(_ r: CGRect, _ i: Int, to p: CGPoint) -> CGRect {
        var a = CGPoint(x: r.minX, y: r.minY), b = CGPoint(x: r.maxX, y: r.maxY)
        if [0, 6, 7].contains(i) { a.x = p.x }; if [2, 3, 4].contains(i) { b.x = p.x }
        if [0, 1, 2].contains(i) { a.y = p.y }; if [4, 5, 6].contains(i) { b.y = p.y }
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    /// 直接給一個框（上次的區域、整個視窗、輸入的大小）
    func choose(_ r: CGRect) { hot = nil; picker.others(than: self); set(r); picker.moved(sel, on: self, busy: false) }
    private func set(_ r: CGRect) {
        let s = host.backingScaleFactor, snap = { (v: CGFloat) in (v * s).rounded() / s }
        let q = r.intersection(bounds); guard !q.isNull else { return }
        sel = CGRect(x: snap(q.minX), y: snap(q.minY), width: max(1, snap(q.width)), height: max(1, snap(q.height))); still()
    }

    // MARK: 滑鼠

    private func at(_ e: NSEvent) -> CGPoint {
        let p = convert(e.locationInWindow, from: nil); return CGPoint(x: min(max(0, p.x), bounds.maxX), y: min(max(0, p.y), bounds.maxY))
    }
    private func knob(_ p: CGPoint) -> Int? { sel.flatMap { r in Self.knobs(r).enumerated().map { ($0, hypot($1.x - p.x, $1.y - p.y)) }.filter { $0.1 < 10 }.min { $0.1 < $1.1 }?.0 } }
    private func hover(_ p: CGPoint) {
        guard sel == nil, picker.pointing || picker.adjustable else { if hot != nil { hot = nil; still() }; return }
        let o = CGDisplayBounds(host.id).origin, q = CGPoint(x: p.x + o.x, y: p.y + o.y), w = picker.windows.first { $0.frame.contains(q) }
        if w?.id != hot?.id { hot = w; still() }
    }
    func track() { hover(convert(window!.mouseLocationOutsideOfEventStream, from: nil)) }
    private func cursor(_ p: CGPoint) {
        if picker.held { return }
        if picker.pointing { NSCursor.pointingHand.set(); return }
        if picker.adjustable, let r = sel {
            if let k = knob(p) {
                let pos: [NSCursor.FrameResizePosition] = [.topLeft, .top, .topRight, .right, .bottomRight, .bottom, .bottomLeft, .left]
                NSCursor.frameResize(position: pos[k], directions: .all).set(); return
            }
            if r.contains(p) { (grab == nil ? NSCursor.openHand : .closedHand).set(); return }
        }
        NSCursor.crosshair.set()
    }
    func aim() { if let w = window { cursor(convert(w.mouseLocationOutsideOfEventStream, from: nil)) } }
    override func cursorUpdate(with e: NSEvent) { cursor(at(e)) }
    override func mouseMoved(with e: NSEvent) { let p = at(e); if window?.isKeyWindow == false { window?.makeKey(); window?.makeFirstResponder(self) }; hover(p); cursor(p) }
    override func mouseExited(with e: NSEvent) { if hot != nil { hot = nil; still() } }

    override func mouseDown(with e: NSEvent) {
        let p = at(e); last = p; dragged = false
        if picker.pointing { if let hot { picker.picked(window: hot, on: host, view: self) }; return }
        if picker.adjustable, let r = sel {
            if let k = knob(p) { grab = .size(k, r); return }
            if r.contains(p) { grab = .move(p, r); cursor(p); return }
        }
        grab = .draw(p)
    }
    override func mouseDragged(with e: NSEvent) {
        let p = at(e); defer { last = p }
        if !dragged, case .draw(let s) = grab, hypot(p.x - s.x, p.y - s.y) < 3 { return }   // 手抖不算拖
        dragged = true
        switch grab {
        case .draw(var s):
            if space { s.x += p.x - last.x; s.y += p.y - last.y; grab = .draw(s) }   // 按住空白鍵：整個框跟著走
            var d = CGPoint(x: p.x - s.x, y: p.y - s.y)
            if e.modifierFlags.contains(.shift) { let m = max(abs(d.x), abs(d.y)); d = CGPoint(x: d.x < 0 ? -m : m, y: d.y < 0 ? -m : m) }
            let o = e.modifierFlags.contains(.option)
            hot = nil; picker.others(than: self)
            let a = o ? CGPoint(x: s.x - d.x, y: s.y - d.y) : s, b = CGPoint(x: s.x + d.x, y: s.y + d.y)
            last = p; set(CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y)))
        case .move(let s, let r):
            var q = r.offsetBy(dx: p.x - s.x, dy: p.y - s.y)
            q.origin.x = min(max(0, q.minX), bounds.maxX - q.width); q.origin.y = min(max(0, q.minY), bounds.maxY - q.height); last = p; set(q)
        case .size(let k, let r): last = p; set(Self.stretch(r, k, to: p))
        case nil: return
        }
        picker.moved(sel, on: self, busy: true)
    }
    override func mouseUp(with e: NSEvent) {
        guard let g = grab else { return }
        grab = nil; let p = at(e)
        if case .draw = g, !dragged || (sel.map { $0.width < 4 || $0.height < 4 } ?? true) {
            if picker.adjustable, let hot { picker.picked(window: hot, on: host, view: self) }   // 點一下＝整個視窗
            else if !picker.adjustable { sel = nil; still() }
            return
        }
        still(); cursor(p)
        if picker.adjustable { picker.moved(sel, on: self, busy: false) } else if let sel { picker.picked(sel, on: host, view: self) }
    }
    override func rightMouseDown(with e: NSEvent) { picker.cancel() }

    // MARK: 鍵盤

    override func keyDown(with e: NSEvent) {
        if picker.held { if Int(e.keyCode) == kVK_Escape { picker.escape() }; return }
        switch Int(e.keyCode) {
        case kVK_Escape: if picker.pointing, picker.kind != .window { picker.toggleWindows() } else { picker.cancel() }
        case kVK_Space:
            if grab != nil { space = true } else if !e.isARepeat, picker.kind == .area || picker.kind == .window { picker.toggleWindows(); cursor(convert(window!.mouseLocationOutsideOfEventStream, from: nil)) }
        case kVK_Return, kVK_ANSI_KeypadEnter: if picker.adjustable, let sel { picker.picked(sel, on: host, view: self) }
        case kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow:
            guard picker.adjustable, let r = sel else { return }
            let n: CGFloat = e.modifierFlags.contains(.shift) ? 10 : 1
            let d = [kVK_LeftArrow: (-n, 0), kVK_RightArrow: (n, 0), kVK_UpArrow: (0, -n), kVK_DownArrow: (0, n)][Int(e.keyCode)]!
            choose(e.modifierFlags.contains(.option) ? CGRect(x: r.minX, y: r.minY, width: max(8, r.width + d.0), height: max(8, r.height + d.1)) : r.offsetBy(dx: d.0, dy: d.1))
        default: break
        }
    }
    override func keyUp(with e: NSEvent) { if Int(e.keyCode) == kVK_Space { space = false } }
}

extension NSColor { static let coral = NSColor(srgbRed: 1, green: 0.478, blue: 0.349, alpha: 1) }
extension Color { static let coral = Color(nsColor: .coral) }

// MARK: - 框底下的控制列

@MainActor final class BarModel: ObservableObject {
    enum Press { case close, full, window, turn(Picker.Kind), resize(CGSize), start }
    @Published var kind = Picker.Kind.all
    @Published var size = CGSize.zero
    var go: (Press) -> Void = { _ in }
}

/// 深色毛玻璃底的小面板，控制列、錄影列、長截圖列都用它
class Hud: Ghost {
    init(_ v: some View, level: NSWindow.Level = NSWindow.Level(NSWindow.Level.screenSaver.rawValue + 1), radius: CGFloat = 14) {
        let h = Touch(rootView: AnyView(v)); host = h
        super.init(.zero, level: level)
        appearance = NSAppearance(named: .darkAqua); hasShadow = true; becomesKeyOnlyIfNeeded = true
        let fx = NSVisualEffectView(); fx.material = .hudWindow; fx.state = .active; fx.blendingMode = .behindWindow; fx.wantsLayer = true
        let n = radius * 2 + 1
        let mask = NSImage(size: NSSize(width: n, height: n), flipped: false) { NSColor.black.setFill(); NSBezierPath(roundedRect: $0, xRadius: radius, yRadius: radius).fill(); return true }
        mask.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius); mask.resizingMode = .stretch; fx.maskImage = mask
        h.translatesAutoresizingMaskIntoConstraints = false; fx.addSubview(h)
        NSLayoutConstraint.activate([h.leadingAnchor.constraint(equalTo: fx.leadingAnchor), h.trailingAnchor.constraint(equalTo: fx.trailingAnchor), h.topAnchor.constraint(equalTo: fx.topAnchor), h.bottomAnchor.constraint(equalTo: fx.bottomAnchor)])
        contentView = fx
    }
    private let host: NSView
    final class Touch: NSHostingView<AnyView> { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true } }
    override func cancelOperation(_ s: Any?) { if Picker.shared.held { Picker.shared.escape() } else if Picker.shared.kind != nil { Picker.shared.cancel() } }
    /// 放在框的下面；放不下就放上面，再不行放在框裡
    func place(under r: CGRect, on s: NSScreen) {
        let z = host.fittingSize, b = CGRect(origin: .zero, size: s.frame.size).insetBy(dx: 10, dy: 10), top = s.frame.maxY - s.visibleFrame.maxY + 6
        let y = r.maxY + 12 + z.height <= b.maxY ? r.maxY + 12 : r.minY - 12 - z.height >= top ? r.minY - 12 - z.height : r.maxY - 16 - z.height
        let x = min(max(b.minX, r.midX - z.width / 2), b.maxX - z.width)
        setFrame(s.global(CGRect(x: x, y: min(max(top, y), b.maxY - z.height), width: z.width, height: z.height)).integral, display: true)
    }
}
final class Bar: Hud { init(_ m: BarModel) { super.init(BarView(m: m)) } }

struct HudButton: View {
    var symbol = "", icon: Icons.Name? = nil; let name: String; var on = false, tint = Color.white; let act: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: act) {
            VStack(spacing: 4) {
                Group { if let icon { Image(nsImage: Icons.menu(icon)).renderingMode(.template) } else { Image(systemName: symbol).font(.system(size: 16, weight: .medium)) } }.frame(height: 19)
                Text(name).font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(on ? Color.coral : tint).frame(minWidth: 46).padding(.vertical, 6).padding(.horizontal, 3)
            .background(RoundedRectangle(cornerRadius: 8).fill(.white.opacity(over ? 0.13 : 0))).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { over = $0 }
    }
}
struct Big: View {
    let name: String; var symbol: String?; var fill = Color.coral; let act: () -> Void
    var body: some View {
        Button(action: act) {
            HStack(spacing: 5) { if let symbol { Image(systemName: symbol) }; Text(name) }.font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                .padding(.horizontal, 14).frame(height: 32).background(Capsule().fill(fill)).contentShape(Capsule())
        }.buttonStyle(.plain)
    }
}
struct Rule: View { var body: some View { Rectangle().fill(.white.opacity(0.15)).frame(width: 1, height: 30).padding(.horizontal, 3) } }

struct BarView: View {
    @ObservedObject var m: BarModel
    @AppStorage("mic") private var mic = false
    @AppStorage("audio") private var audio = false
    @AppStorage("recCursor") private var cursor = true
    @AppStorage("clicks") private var clicks = true
    @AppStorage("wait") private var wait = 5
    @AppStorage("gif") private var gif = false
    var body: some View {
        HStack(spacing: 2) {
            HudButton(symbol: "xmark", name: T("close"), tint: .white.opacity(0.7)) { m.go(.close) }
            Rule()
            switch m.kind {
            case .record:
                HudButton(icon: .screen, name: T("hud.full")) { m.go(.full) }
                HudButton(icon: .window, name: T("hud.window")) { m.go(.window) }
                Rule()
                HudButton(symbol: mic ? "mic.fill" : "mic.slash", name: T("hud.mic"), on: mic) { mic.toggle() }
                HudButton(symbol: audio ? "speaker.wave.2.fill" : "speaker.slash", name: T("hud.audio"), on: audio) { audio.toggle() }
                HudButton(symbol: "cursorarrow", name: T("hud.pointer"), on: cursor) { cursor.toggle() }
                HudButton(symbol: "cursorarrow.click.2", name: T("hud.clicks"), on: clicks && cursor) { clicks.toggle(); if clicks { cursor = true } }
                Rule(); Size(m: m); Rule()
                Big(name: "GIF", symbol: "photo.stack", fill: .white.opacity(0.2)) { gif = true; m.go(.start) }
                Big(name: T("hud.record"), symbol: "record.circle") { gif = false; m.go(.start) }.padding(.leading, 5)
            case .scroll:
                Text(T("hud.frame")).font(.system(size: 12)).foregroundStyle(.white.opacity(0.75)).padding(.horizontal, 6)
                Size(m: m); Rule()
                Big(name: T("hud.start")) { m.go(.start) }
            case .timer:
                Picker_(value: $wait); Rule(); Size(m: m); Rule()
                Big(name: T("hud.startTimer"), symbol: "timer") { m.go(.start) }
            default:
                HudButton(icon: .screen, name: T("hud.full")) { m.go(.full) }
                HudButton(icon: .window, name: T("hud.window")) { m.go(.window) }
                HudButton(icon: .scroll, name: T("hud.scroll")) { m.go(.turn(.scroll)) }
                HudButton(icon: .timer, name: T("hud.timer")) { m.go(.turn(.timer)) }
                HudButton(icon: .record, name: T("hud.record")) { m.go(.turn(.record)) }
                Rule(); Size(m: m); Rule()
                Big(name: T("hud.shoot"), symbol: "camera.fill") { m.go(.start) }
            }
        }
        .padding(.leading, 6).padding(.trailing, 10).padding(.vertical, 6).fixedSize()
    }
    struct Picker_: View {
        @Binding var value: Int
        var body: some View {
            HStack(spacing: 3) { ForEach([3, 5, 10], id: \.self) { n in
                Button { value = n } label: { Text(T("hud.seconds", n)).font(.system(size: 12, weight: .medium)).foregroundStyle(value == n ? Color.coral : .white).padding(.horizontal, 9).frame(height: 28)
                    .background(RoundedRectangle(cornerRadius: 7).fill(.white.opacity(value == n ? 0.15 : 0))).contentShape(Rectangle()) }.buttonStyle(.plain)
            } }
        }
    }
    struct Size: View {
        @ObservedObject var m: BarModel
        @State private var w = ""
        @State private var h = ""
        var body: some View {
            HStack(spacing: 4) {
                field($w); Text("×").font(.system(size: 12)).foregroundStyle(.white.opacity(0.5)); field($h)
            }.padding(.horizontal, 4).onAppear(perform: read).onChange(of: m.size) { read() }
        }
        private func read() { w = "\(Int(m.size.width.rounded()))"; h = "\(Int(m.size.height.rounded()))" }
        private func field(_ t: Binding<String>) -> some View {
            TextField("", text: t).textFieldStyle(.plain).font(.system(size: 12).monospacedDigit()).multilineTextAlignment(.center).frame(width: 40, height: 24)
                .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.12)))
                .onSubmit { if let a = Double(w), let b = Double(h), a > 7, b > 7 { m.go(.resize(CGSize(width: a, height: b))) } else { read() } }
        }
    }
}
