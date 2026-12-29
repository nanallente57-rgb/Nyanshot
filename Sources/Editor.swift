import AppKit
import SwiftUI

/// 標註視窗：上面工具、中間圖、下面縮放／拖出去／拷貝／儲存
@MainActor final class Editor: NSObject, NSWindowDelegate, NSToolbarDelegate {
    static var open: [Editor] = []
    let desk: Desk, window: NSWindow
    private let scroll = NSScrollView(), canvas: Canvas
    private var done = false, first: Desk.Page
    private static let mid = NSToolbarItem.Identifier("tools"), look = NSToolbarItem.Identifier("look"), back = NSToolbarItem.Identifier("undo")

    static func open(_ t: Item) {
        guard t.image != nil || t.base != nil else { return }
        let e = Editor(t); open.append(e); NSApp.setActivationPolicy(.regular); e.show()
    }

    #if SELFTEST
    /// 不放上螢幕，只拿來畫圖
    static func still(_ t: Item, _ z: CGSize) -> Editor { let e = Editor(t); e.window.setFrame(CGRect(x: -9000, y: -9000, width: z.width, height: z.height), display: false); e.fit(); return e }
    #endif
    func speak() { window.title = T("annotate"); desk.objectWillChange.send() }
    private init(_ t: Item) {
        desk = Desk(t); canvas = Canvas(desk); first = desk.page
        window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        super.init()
        let w = window; w.title = T("annotate"); w.titleVisibility = .hidden; w.isReleasedWhenClosed = false; w.delegate = self; w.minSize = NSSize(width: 900, height: 420); w.tabbingMode = .disallowed; w.collectionBehavior = [.fullScreenPrimary]
        let bar = NSToolbar(identifier: "nyanshot"); bar.delegate = self; bar.displayMode = .iconOnly; bar.allowsUserCustomization = false; w.toolbar = bar; w.toolbarStyle = .unified

        let clip = Center(); clip.drawsBackground = true; clip.backgroundColor = NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 0.13, alpha: 1) : NSColor(white: 0.87, alpha: 1) }; scroll.contentView = clip; scroll.documentView = canvas; scroll.hasVerticalScroller = true; scroll.hasHorizontalScroller = true; scroll.autohidesScrollers = true
        scroll.allowsMagnification = true; scroll.minMagnification = 0.05; scroll.maxMagnification = 8; scroll.usesPredominantAxisScrolling = false
        let foot = NSHostingView(rootView: Foot(desk: desk, act: { [weak self] in self?.act($0) }))
        let box = NSView(); w.contentView = box
        for v in [scroll, foot] as [NSView] { v.translatesAutoresizingMaskIntoConstraints = false; box.addSubview(v) }
        NSLayoutConstraint.activate([scroll.topAnchor.constraint(equalTo: box.topAnchor), scroll.leadingAnchor.constraint(equalTo: box.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: foot.topAnchor), foot.leadingAnchor.constraint(equalTo: box.leadingAnchor), foot.trailingAnchor.constraint(equalTo: box.trailingAnchor), foot.bottomAnchor.constraint(equalTo: box.bottomAnchor), foot.heightAnchor.constraint(equalToConstant: 48)])
        canvas.onFit = { [weak self] in self?.fit() }; canvas.onCopy = { [weak self] in self?.act(.copy) }
        NotificationCenter.default.addObserver(self, selector: #selector(zoomed), name: NSScrollView.didEndLiveMagnifyNotification, object: scroll)
    }

    private func show() {
        let v = desk.item.home.visibleFrame, z = desk.view.size, chrome = CGSize(width: 64, height: 52 + 48 + 48)
        let w = min(max(z.width + chrome.width, 940), v.width * 0.92), h = min(max(z.height + chrome.height, 460), v.height * 0.92)
        window.setFrame(CGRect(x: v.midX - w / 2, y: v.midY - h / 2, width: w, height: h).integral, display: false)
        NSApp.activate(); window.makeKeyAndOrderFront(nil); window.makeFirstResponder(canvas); window.layoutIfNeeded(); fit()
    }
    /// 圖比視窗大就縮到剛好；很長的長截圖只對齊寬度，從頭看
    func fit() {
        window.layoutIfNeeded(); let z = desk.view.size, i = scroll.contentInsets, b = scroll.frame.size, a = CGSize(width: b.width - 40, height: b.height - i.top - i.bottom - 32)
        let byW = a.width / z.width, byH = a.height / z.height, long = z.height / z.width > 2.5
        zoom(min(1, long ? max(byW < 1 ? byW : 1, byH) : min(byW, byH)))
        if long, desk.tool != .crop { canvas.scroll(NSPoint(x: 0, y: -i.top)) }
    }
    func zoom(_ m: CGFloat) { scroll.magnification = m; zoomed() }
    @objc private func zoomed() { desk.zoom = scroll.magnification; canvas.redraw() }
    @objc func bigger(_ s: Any?) { zoom(min(8, scroll.magnification * 1.25)) }
    @objc func smaller(_ s: Any?) { zoom(max(0.05, scroll.magnification / 1.25)) }
    @objc func actual(_ s: Any?) { zoom(1) }
    @objc func whole(_ s: Any?) { fit() }

    enum Do { case copy, save, saveAs, pin, bigger, smaller, actual, fit }
    /// 把標註寫回那張截圖
    private func commit() {
        canvas.endText(); if desk.tool == .crop { desk.tool = .pick }
        guard desk.page != first else { return }; first = desk.page
        let t = desk.item; t.base = desk.base; t.marks = desk.page.marks; t.crop = desk.page.crop; t.put(desk.bake())
    }
    func file() -> URL { commit(); return desk.item.file }
    var thumb: CGImage? { desk.item.thumb }
    func close(done d: Bool) { done = d; window.close() }
    func act(_ a: Do) {
        switch a {
        case .copy: commit(); desk.item.copy(); close(done: true)
        case .save: commit(); if desk.item.save() != nil { close(done: true) }
        case .saveAs: commit(); desk.item.saveAs()
        case .pin: commit(); if let i = desk.item.image { Pin.show(i, scale: desk.item.scale, on: window.screen ?? .underMouse, cat: desk.item.cat) }; close(done: true)
        case .bigger: bigger(nil); case .smaller: smaller(nil); case .actual: actual(nil); case .fit: fit()
        }
    }
    @objc func copyAll(_ s: Any?) { act(.copy) }
    @objc func saveDocument(_ s: Any?) { act(.save) }
    @objc func saveDocumentAs(_ s: Any?) { act(.saveAs) }

    /// 關掉視窗＝回到左下角的卡片，畫的東西都還在
    func windowWillClose(_ n: Notification) {
        if !done { commit(); Shelf.shared.add(desk.item) }
        Self.open.removeAll { $0 === self }
        if Self.open.isEmpty, !App.shared.busyWindows { NSApp.setActivationPolicy(.accessory) }
    }

    func toolbarDefaultItemIdentifiers(_ t: NSToolbar) -> [NSToolbarItem.Identifier] { [.flexibleSpace, Self.mid, .flexibleSpace, Self.look, Self.back] }
    func toolbarAllowedItemIdentifiers(_ t: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarDefaultItemIdentifiers(t) }
    func toolbar(_ t: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier, willBeInsertedIntoToolbar f: Bool) -> NSToolbarItem? {
        let i = NSToolbarItem(itemIdentifier: id); i.visibilityPriority = .high
        switch id { case Self.mid: i.view = NSHostingView(rootView: Tools(desk: desk)); case Self.look: i.view = NSHostingView(rootView: Look(desk: desk)); case Self.back: i.view = NSHostingView(rootView: Back(desk: desk)); default: return nil }
        return i
    }
}

/// 圖比視窗小時放中間
private final class Center: NSClipView {
    override func constrainBoundsRect(_ b: NSRect) -> NSRect {
        var r = super.constrainBoundsRect(b); guard let d = documentView else { return r }
        let top = contentInsets.top / max(0.01, (superview as? NSScrollView)?.magnification ?? 1), h = r.height - top
        if d.frame.width < r.width { r.origin.x = (d.frame.width - r.width) / 2 }
        if d.frame.height < h { r.origin.y = (d.frame.height - h) / 2 - top }
        return r
    }
}

private struct Tools: View {
    @ObservedObject var desk: Desk
    var body: some View {
        HStack(spacing: 1) { ForEach(Tool.allCases) { t in
            if t == .box { Divider().frame(height: 18).padding(.horizontal, 4) }
            Button { desk.tool = t } label: {
                Group { if t == .text { Text(verbatim: "T").font(.system(size: 16, weight: .semibold, design: .serif)) } else { Image(systemName: t.symbol).font(.system(size: 14, weight: .medium)) } }.foregroundStyle(desk.tool == t ? Color.white : .primary).frame(width: 30, height: 28)
                    .background(RoundedRectangle(cornerRadius: 8).fill(desk.tool == t ? Color.coral : .clear)).contentShape(Rectangle())
            }.buttonStyle(.plain).help(t.name + T("paren", t.key.uppercased())).accessibilityLabel(t.name)
        } }.padding(.horizontal, 5).fixedSize()
    }
}
private struct Look: View {
    @ObservedObject var desk: Desk
    @State private var open = false
    var body: some View {
        HStack(spacing: 8) {
            Button { open.toggle() } label: { dot(desk.color, 18) }.buttonStyle(.plain).help(T("ed.color")).accessibilityLabel(T("ed.color"))
                .popover(isPresented: $open, arrowEdge: .bottom) { HStack(spacing: 9) {
                    ForEach(Mark.colors.indices, id: \.self) { i in Button { desk.color = Mark.colors[i]; Prefs.d.set(i, forKey: "markColor"); open = false } label: { dot(Mark.colors[i], 22) }.buttonStyle(.plain) }
                    ColorPicker("", selection: Binding(get: { Color(nsColor: desk.color) }, set: { desk.color = NSColor($0) })).labelsHidden()
                }.padding(12) }
            HStack(spacing: 1) { ForEach(0..<5) { n in
                Button { desk.size = n } label: { Circle().fill(desk.size == n ? Color.coral : .primary.opacity(0.55)).frame(width: 4 + CGFloat(n) * 2.6, height: 4 + CGFloat(n) * 2.6).frame(width: 20, height: 28).contentShape(Rectangle()) }.buttonStyle(.plain)
            } }.help(T("ed.size")).accessibilityLabel(T("ed.size"))
            Button { desk.fill.toggle() } label: { Image(systemName: desk.fill ? "square.fill" : "square").font(.system(size: 14, weight: .medium)).foregroundStyle(desk.fill ? Color.coral : .primary).frame(width: 26, height: 28).contentShape(Rectangle()) }
                .buttonStyle(.plain).help(T("ed.fillTip")).accessibilityLabel(T("ed.fill"))
        }.padding(.horizontal, 9).fixedSize()
    }
    private func dot(_ c: NSColor, _ d: CGFloat) -> some View { Circle().fill(Color(nsColor: c)).overlay(Circle().strokeBorder(.primary.opacity(0.25), lineWidth: 1)).frame(width: d, height: d).contentShape(Circle()) }
}
private struct Back: View {
    @ObservedObject var desk: Desk
    var body: some View {
        HStack(spacing: 2) { b("arrow.uturn.backward", T("undo"), desk.past.isEmpty) { desk.undo() }; b("arrow.uturn.forward", T("redo"), desk.next.isEmpty) { desk.redo() } }.padding(.horizontal, 5).fixedSize()
    }
    private func b(_ s: String, _ n: String, _ off: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Image(systemName: s).font(.system(size: 13, weight: .medium)).frame(width: 28, height: 28).contentShape(Rectangle()) }.buttonStyle(.plain).disabled(off).opacity(off ? 0.35 : 1).help(n).accessibilityLabel(n)
    }
}
private struct Foot: View {
    @ObservedObject var desk: Desk
    let act: (Editor.Do) -> Void
    var body: some View {
        ZStack {
            HStack(spacing: 8) {
                Menu("\(Int((desk.zoom * 100).rounded()))%") { Button(T("fit")) { act(.fit) }; Button(T("actual")) { act(.actual) }; Divider(); Button(T("zoomIn")) { act(.bigger) }; Button(T("zoomOut")) { act(.smaller) } }.menuStyle(.borderlessButton).fixedSize()
                Text("\(Int(desk.view.width)) × \(Int(desk.view.height))").font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
                Spacer()
                if desk.tool == .crop {
                    Button(T("cancel")) { desk.canvas?.cancelCrop() }; Button(T("tool.crop")) { desk.tool = .pick }.buttonStyle(.borderedProminent).tint(.coral)
                } else {
                    Button { act(.pin) } label: { Image(systemName: "pin") }.help(T("pin")).accessibilityLabel(T("pin"))
                    Button(T("copy")) { act(.copy) }.help(T("ed.copyTip")); Button(T("save")) { act(.save) }.buttonStyle(.borderedProminent).tint(.coral).help(T("ed.saveTip", Prefs.folderName))
                }
            }
            DragOut(lang: Words.now).frame(width: 104, height: 28)
        }.padding(.horizontal, 14).frame(maxWidth: .infinity, maxHeight: .infinity).background(.bar)
    }
}
/// 「拖出去」：直接把畫好的圖拖進聊天視窗或資料夾
private struct DragOut: NSViewRepresentable {
    let lang: Lang   // 換語言時才會重畫
    func makeNSView(context: Context) -> Handle { Handle() }
    func updateNSView(_ v: Handle, context: Context) { v.speak() }
    final class Handle: NSView, NSDraggingSource {
        private var down: NSPoint?
        private let l = NSTextField(labelWithString: "")
        func speak() { toolTip = T("ed.dragTip"); l.stringValue = "⠿ " + T("ed.drag") }
        override init(frame: NSRect) {
            super.init(frame: frame); wantsLayer = true; speak(); l.font = .systemFont(ofSize: 12, weight: .medium); l.textColor = .secondaryLabelColor; l.translatesAutoresizingMaskIntoConstraints = false; addSubview(l)
            NSLayoutConstraint.activate([l.centerXAnchor.constraint(equalTo: centerXAnchor), l.centerYAnchor.constraint(equalTo: centerYAnchor)])
        }
        required init?(coder: NSCoder) { nil }
        override var mouseDownCanMoveWindow: Bool { false }
        override func hitTest(_ p: NSPoint) -> NSView? { frame.contains(p) ? self : nil }
        override func updateLayer() { layer?.cornerRadius = 14; layer?.backgroundColor = NSColor.quaternaryLabelColor.cgColor }
        override var wantsUpdateLayer: Bool { true }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
        override func mouseDown(with e: NSEvent) { down = e.locationInWindow }
        override func mouseDragged(with e: NSEvent) {
            guard let d = down, hypot(e.locationInWindow.x - d.x, e.locationInWindow.y - d.y) > 4, let ed = Editor.open.first(where: { $0.window === window }) else { return }
            down = nil; let i = NSDraggingItem(pasteboardWriter: ed.file() as NSURL), at = convert(e.locationInWindow, from: nil)
            let z = ed.thumb.map { CGSize(width: $0.width, height: $0.height) } ?? CGSize(width: 4, height: 3), k = min(150 / z.width, 110 / z.height)
            i.setDraggingFrame(CGRect(x: at.x - z.width * k / 2, y: at.y - z.height * k / 2, width: z.width * k, height: z.height * k), contents: ed.thumb.map { NSImage(cgImage: $0, size: z) }); beginDraggingSession(with: [i], event: e, source: self)
        }
        func draggingSession(_ s: NSDraggingSession, sourceOperationMaskFor c: NSDraggingContext) -> NSDragOperation { c == .outsideApplication ? .copy : [] }
        func draggingSession(_ s: NSDraggingSession, endedAt p: NSPoint, operation o: NSDragOperation) { if !o.isEmpty { Editor.open.first { $0.window === window }?.close(done: true) } }
    }
}
