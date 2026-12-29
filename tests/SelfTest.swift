import AppKit
import AVFoundation
import ScreenCaptureKit
import SwiftUI

/// 只編進測試版。NYANSHOT_TEST=area,bars,edit,scroll,record,misc；結果和截圖放在 ~/Library/Caches/app.nyanshot.Nyanshot.test/test。只拍自己的視窗。
@MainActor enum SelfTest {
    static let out = Item.cache.appending(path: "test")
    static var win: NSWindow!; static let grey = CGColor(gray: 0.75, alpha: 1)
    static func say(_ s: String) { print(s); fflush(stdout) }
    static func nap(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
    /// 只拍本程式的視窗
    static func snap(_ name: String, _ r: CGRect? = nil) async {
        let mine = Set(NSApp.windows.filter(\.isVisible).compactMap { CGWindowID(exactly: $0.windowNumber) })
        guard let c = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true), let d = c.displays.first else { say("snap failed"); return }
        let g = SCStreamConfiguration(), q = r ?? CGRect(origin: .zero, size: CGSize(width: d.width, height: d.height)); g.sourceRect = q; g.width = Int(q.width * 2); g.height = Int(q.height * 2); g.showsCursor = false; g.backgroundColor = Self.grey
        guard let i = try? await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(display: d, including: c.windows.filter { mine.contains($0.windowID) }), configuration: g) else { say("snap failed"); return }
        Pic.write(i, scale: 2, to: out.appending(path: name + ".png"))
    }
    static func drag(_ v: NSView, _ a: CGPoint, _ b: CGPoint, steps: Int = 12, up: Bool = true, flags: NSEvent.ModifierFlags = []) async {
        func ev(_ t: NSEvent.EventType, _ p: CGPoint) -> NSEvent { NSEvent.mouseEvent(with: t, location: v.convert(p, to: nil), modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: v.window!.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
        v.mouseDown(with: ev(.leftMouseDown, a))
        for i in 1...steps { let k = CGFloat(i) / CGFloat(steps); v.mouseDragged(with: ev(.leftMouseDragged, CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k))); await nap(0.012) }
        if up { v.mouseUp(with: ev(.leftMouseUp, b)) }
    }
    static func veil() -> VeilView? { NSApp.windows.compactMap { ($0 as? Veil)?.view }.first }
    static func lines(_ n: Int) -> NSView {
        let t = NSTextView(frame: CGRect(x: 0, y: 0, width: 560, height: 400)); t.isEditable = false; t.textContainerInset = NSSize(width: 24, height: 24); t.isVerticallyResizable = true; t.backgroundColor = .white
        let s = NSMutableAttributedString(); let words = ["貓", "窗台", "午後", "紙箱", "毛線", "魚乾", "腳印", "打盹", "尾巴", "陽光"]
        for i in 1...n { s.append(NSAttributedString(string: "\(i). " + (0..<(3 + i * 7 % 9)).map { words[($0 * 3 + i * 5) % 10] }.joined(separator: "、") + "\n", attributes: [.font: NSFont.systemFont(ofSize: i % 9 == 0 ? 24 : 15, weight: i % 9 == 0 ? .bold : .regular), .foregroundColor: i % 5 == 0 ? NSColor.systemBlue : .black])) }
        t.textStorage!.setAttributedString(s); t.layoutManager!.ensureLayout(for: t.textContainer!); t.sizeToFit(); return t
    }
    static func stage(_ n: Int = 60) -> NSScrollView {
        win = NSWindow(contentRect: CGRect(x: min(700, NSScreen.main!.frame.width - 740), y: 300, width: 560, height: 420), styleMask: [.titled, .closable], backing: .buffered, defer: false); win.title = "測試"; win.level = .floating; win.isReleasedWhenClosed = false
        let s = NSScrollView(frame: win.contentView!.bounds); s.documentView = lines(n); s.hasVerticalScroller = false; win.contentView = s; win.orderFrontRegardless(); return s
    }

    static func go() {
        guard let t = ProcessInfo.processInfo.environment["NYANSHOT_TEST"] else {   // 被重新打開的那個：留個記號，等一下自己結束
            let f = out.appending(path: "again"); try? Data(((try? String(contentsOf: f, encoding: .utf8)) ?? "").appending("\(getpid()) ").utf8).write(to: f); DispatchQueue.main.asyncAfter(deadline: .now() + 6) { exit(0) }; return
        }
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true); Prefs.d.set(false, forKey: "sound")
        DispatchQueue.main.asyncAfter(deadline: .now() + 90) { say("timeout"); exit(3) }
        Task {
            for x in t.split(separator: ",") {
                switch x { case "press": await presses(); case "area": await area(); case "bars": await bars(); case "edit": await edit(); case "scroll": await scroll(); case "auto": await auto(); case "allow": await allow(); case "real": await real(); case "record": await record(); case "misc": await misc(); case "options": await options(); case "ratio": await ratio(); case "click": await click(); case "cat": await cat(); case "cold": await cold(); case "lost": await lost(); case "pins": await pins(); case "pinui": await pinui(); case "paws": await paws(); case "tap": await tap(); case "tidy": await tidy(); case "again": await again(); case "asks": await asks(); case "pictures": await Pictures.all(); case "looks": await looks(); case "words": await wordsOnScreen(); case "more": await more(); case "menu": let win = stage(); await nap(0.4); App.shared.popMenu(NSPoint(x: 560, y: 880)); win.window?.close(); default: say("? \(x)") }
            }
            say("done"); exit(0)
        }
    }

    /// 像真的一樣按選單列的貓：按下、放開（放開的時候選單開著，會被選單收走）、關掉選單。之後 App 不能還卡在等放開
    static func press(_ right: Bool) async -> (opened: Bool, stuck: Bool) {
        let b = App.shared.cat, w = b.window!, p = b.convert(NSPoint(x: b.bounds.midX, y: b.bounds.midY), to: nil); var opened = false
        func ev(_ t: NSEvent.EventType) -> NSEvent { NSEvent.mouseEvent(with: t, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
        let o = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: App.shared.menuForTest, queue: nil) { _ in opened = true }
        NSApp.postEvent(ev(right ? .rightMouseDown : .leftMouseDown), atStart: false); await nap(0.4)
        if !opened { NSApp.postEvent(ev(right ? .rightMouseUp : .leftMouseUp), atStart: false); await nap(0.4); if opened { App.shared.menuForTest.cancelTrackingWithoutAnimation(); await nap(0.5) } }
        else { NSApp.postEvent(ev(right ? .rightMouseUp : .leftMouseUp), atStart: false); await nap(0.3); App.shared.menuForTest.cancelTrackingWithoutAnimation(); await nap(0.5) }
        let stuck = RunLoop.main.currentMode == .eventTracking; NotificationCenter.default.removeObserver(o)
        if stuck { NSApp.postEvent(ev(right ? .rightMouseUp : .leftMouseUp), atStart: false); await nap(0.3) }
        return (opened, stuck)
    }
    static func presses() async {
        await nap(0.5)
        for (n, r) in [("right", true), ("left", false), ("right again", true)] { let x = await press(r); say("\(n) click on the menu bar cat: opened \(x.opened) (want true), stuck \(x.stuck) (want false)") }
    }

    static func area() async {
        _ = stage(); await nap(0.4)
        App.shared.take(.area); await nap(0.35); guard let v = veil() else { say("no veil"); return }
        await drag(v, CGPoint(x: 720, y: 300), CGPoint(x: 1200, y: 600), up: false); await snap("area-drag", CGRect(x: 600, y: 200, width: 800, height: 520))
        let t = Date(); await drag(v, CGPoint(x: 720, y: 300), CGPoint(x: 1200, y: 600)); while Shelf.shared.cards.isEmpty, Date().timeIntervalSince(t) < 3 { await nap(0.01) }
        say("release to card ms \(Int(Date().timeIntervalSince(t) * 1000) - 150)"); guard let c = Shelf.shared.cards.first else { say("no card"); return }
        say("area image \(c.item.image!.width)x\(c.item.image!.height) file \((try? Data(contentsOf: c.item.file).count) ?? 0)"); Pic.write(c.item.image!, scale: 2, to: out.appending(path: "area-result.png"))
        await nap(0.5); await snap("card", CGRect(x: 0, y: 700, width: 420, height: 282))
        c.contentView!.mouseEntered(with: NSEvent.enterExitEvent(with: .mouseEntered, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: c.windowNumber, context: nil, eventNumber: 0, trackingNumber: 0, userData: nil)!)
        await nap(0.4); await snap("card-hover", CGRect(x: 0, y: 700, width: 420, height: 282))
        // 視窗
        App.shared.take(.window); await nap(0.35); let id = CGWindowID(win.windowNumber)
        if let w = Shooter.windows().first(where: { $0.id == id }) { Picker.shared.picked(window: w, on: NSScreen.main!, view: v) } else { say("test window not listed") }
        await nap(0.8); if let i = Shelf.shared.cards.last?.item.image { say("window image \(i.width)x\(i.height) alpha \(i.alphaInfo.rawValue)"); Pic.write(i, scale: 2, to: out.appending(path: "window-result.png")) }
        await snap("cards2", CGRect(x: 0, y: 500, width: 420, height: 482))
        let n = Shelf.shared.cards.count; Shelf.shared.cards.last?.act(.copy); await nap(0.3); say("copy: cards \(n)→\(Shelf.shared.cards.count) pasteboard \(NSPasteboard.general.types?.map(\.rawValue) ?? [])")
        Shelf.shared.reopen(); await nap(0.4); say("reopen: \(Shelf.shared.cards.count) image \(Shelf.shared.cards.last?.item.image != nil)"); Shelf.shared.shutAll(); win.close(); await nap(0.3)
    }
    static func bars() async {
        _ = stage(); await nap(0.3)
        for (a, n) in [(Act.all, "all"), (.record, "record"), (.scroll, "scroll"), (.timer, "timer")] {
            App.shared.take(a); await nap(0.3); guard let v = veil() else { return }
            if a != .all { await drag(v, CGPoint(x: 520, y: 250), CGPoint(x: 1100, y: 640)) } else { v.choose(CGRect(x: 520, y: 250, width: 580, height: 390)) }
            await nap(0.35); await snap("bar-\(n)", CGRect(x: 330, y: 200, width: 960, height: 540)); Picker.shared.cancel(); await nap(0.2)
        }
        win.close()
    }
    static func keyCanvas() -> Canvas { func find(_ v: NSView) -> Canvas? { (v as? Canvas) ?? v.subviews.lazy.compactMap(find).first }; return NSApp.windows.lazy.compactMap { $0.contentView.flatMap(find) }.first! }
    static func edit() async {
        let v = lines(26), b = v.bitmapImageRepForCachingDisplay(in: CGRect(x: 0, y: 0, width: 760, height: 480))!; v.setFrameSize(NSSize(width: 760, height: 480)); v.cacheDisplay(in: CGRect(x: 0, y: 0, width: 760, height: 480), to: b)
        let i = b.cgImage!, t = Item(image: i, scale: CGFloat(i.width) / 760); Editor.open(t); await nap(0.8); guard let e = Editor.open.first, let c = e.desk.canvas else { say("no editor"); return }
        let d = e.desk; func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        d.tool = .box; await drag(c, at(20, 20), at(250, 90)); d.chosen = nil; d.tool = .arrow; await drag(c, at(520, 70), at(300, 60)); d.tool = .oval; await drag(c, at(300, 150), at(420, 210)); d.color = Mark.colors[4]
        d.tool = .number; await drag(c, at(60, 140), at(60, 140), steps: 1); await drag(c, at(60, 190), at(60, 190), steps: 1); d.color = Mark.colors[0]
        d.tool = .mosaic; await drag(c, at(40, 230), at(330, 290)); d.tool = .marker; await drag(c, at(30, 330), at(330, 334)); d.tool = .pen; await drag(c, at(450, 240), at(640, 320)); d.tool = .line; await drag(c, at(450, 340), at(700, 340))
        d.tool = .text; await drag(c, at(470, 150), at(470, 150), steps: 1); await nap(0.1)
        if let tv = e.window.firstResponder as? NSTextView { tv.insertText("這隻貓在看你", replacementRange: NSRange(location: NSNotFound, length: 0)); c.endText() } else { say("text editor did not open") }
        d.fill = true; d.tool = .text; await drag(c, at(470, 400), at(470, 400), steps: 1); (e.window.firstResponder as? NSTextView)?.insertText("有底色的字", replacementRange: NSRange(location: NSNotFound, length: 0)); c.endText(); d.fill = false
        do {   // 單鍵切工具，照 CleanShot
            let cv = keyCanvas(), d = cv.desk; let was = (d.tool, d.fill, d.size)
            func hit(_ c: String, _ f: NSEvent.ModifierFlags = []) { cv.keyDown(with: NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: f, timestamp: 0, windowNumber: cv.window!.windowNumber, context: nil, characters: c, charactersIgnoringModifiers: c, isARepeat: false, keyCode: 200)!) }
            var got = ""; for c in ["v", "k", "r", "e", "a", "l", "t", "p", "c", "d", "m", "f"] { hit(c); got += "\(c)=\(d.tool)\(d.fill ? "+fill" : "") " }; say("keys \(got)")
            let z = d.size; hit("`"); let up = d.size; hit("+"); say("size ` \(z)→\(up) + →\(d.size)"); d.chosen = nil; d.tool = was.0; d.fill = was.1; d.size = was.2
        }
        say("marks \(d.page.marks.count) (want 11) undo \(d.past.count)"); d.tool = .pick; d.chosen = d.page.marks.first?.id; await nap(0.3)
        await snap("editor", CGRect(x: 0, y: 0, width: 1512, height: 982)); Pic.write(d.bake(), scale: 2, to: out.appending(path: "editor-bake.png"))
        let n = d.page.marks.count; d.undo(); say("undo \(n)→\(d.page.marks.count)"); d.redo(); say("redo \(d.page.marks.count)")
        await drag(c, at(20, 50), at(60, 80)); say("moved box to \(d.page.marks.first(where: { $0.tool == .box })!.rect)")
        d.tool = .crop; await nap(0.2); await drag(c, at(10, 10), at(560, 300)); await nap(0.2); await snap("editor-crop", CGRect(x: 0, y: 0, width: 1512, height: 982)); d.tool = .pick; await nap(0.2)
        say("crop \(String(describing: d.page.crop)) bake \(d.bake().width)x\(d.bake().height)"); await snap("editor-cropped", CGRect(x: 0, y: 0, width: 1512, height: 982))
        e.window.close(); await nap(0.6); say("back to card \(Shelf.shared.cards.count) image \(t.image!.width)x\(t.image!.height)"); Shelf.shared.cards.first?.act(.edit); await nap(0.5); say("reopened marks \(Editor.open.first?.desk.page.marks.count ?? -1)"); Editor.open.first?.close(done: true); Shelf.shared.shutAll()
        // 很長的長截圖
        let l = lines(420), z = CGRect(x: 0, y: 0, width: 560, height: 9000), lb = l.bitmapImageRepForCachingDisplay(in: z)!; l.setFrameSize(z.size); l.cacheDisplay(in: z, to: lb); let li = lb.cgImage!, lt = Item(image: li, scale: CGFloat(li.width) / 560); var s = Date(); Editor.open(lt); await nap(0.05); say("long image \(li.width)x\(li.height) editor opens in \(Int(Date().timeIntervalSince(s) * 1000)) ms"); await nap(0.8)
        await snap("editor-long", CGRect(x: 0, y: 0, width: 1512, height: 982)); if let e = Editor.open.first { e.desk.tool = .box; s = Date(); await drag(e.desk.canvas!, at(30, 60), at(300, 200), steps: 30); say("30 drags \(Int(Date().timeIntervalSince(s) * 1000)) ms (sleep 360)"); e.close(done: true) }
    }
    static func scroll() async {
        let s = stage(90), doc = s.documentView!; await nap(0.3); App.shared.take(.scroll); await nap(0.3); guard let v = veil() else { return }
        let f = win.convertToScreen(s.frame), top = NSScreen.main!.frame.maxY, r = CGRect(x: f.minX, y: top - f.maxY, width: f.width, height: f.height)
        v.choose(r); await nap(0.1); Picker.shared.picked(r, on: NSScreen.main!, view: v); await nap(0.7)
        let end = doc.frame.height - s.contentSize.height; var y: CGFloat = 0, i = 0
        while y < end { y = min(end, y + 5 + CGFloat(i % 40)); s.contentView.scroll(to: NSPoint(x: 0, y: y)); s.reflectScrolledClipView(s.contentView); i += 1; if i == 45 { await snap("scroll-live") }; await nap(0.016) }
        await nap(0.5); let fin = Date(); Scroller.shared.done(); for _ in 0..<200 where Shelf.shared.cards.isEmpty { await nap(0.1) }
        guard let g = Shelf.shared.cards.first?.item.image else { say("no long image"); return }
        say("finish ms \(Int(Date().timeIntervalSince(fin) * 1000)) steps \(i)"); say("long \(g.width)x\(g.height) want \(Int(r.width * 2))x\(Int(doc.frame.height * 2))"); Pic.write(g, scale: 2, to: out.appending(path: "scroll-result.png"))
        let b = doc.bitmapImageRepForCachingDisplay(in: doc.bounds)!; doc.cacheDisplay(in: doc.bounds, to: b); Pic.write(b.cgImage!, scale: 2, to: out.appending(path: "scroll-want.png")); Shelf.shared.shutAll(); win.close(); await nap(0.4)
    }
    /// 框住測試視窗，開始長截圖
    private static func framed(_ n: Int, wide: Bool = false) async -> (NSScrollView, CGRect)? {
        let s = stage(n); if wide { win.setFrame(NSRect(x: 60, y: 260, width: NSScreen.main!.frame.width - 120, height: 460), display: true); s.documentView!.setFrameSize(NSSize(width: win.frame.width, height: s.documentView!.frame.height)); s.contentView.scroll(to: .zero) }; await nap(0.3); App.shared.take(.scroll); await nap(0.3); guard let v = veil() else { say("no veil"); return nil }
        let f = win.convertToScreen(s.frame), top = NSScreen.main!.frame.maxY, r = CGRect(x: f.minX, y: top - f.maxY, width: f.width, height: f.height)
        v.choose(r); await nap(0.1); Picker.shared.picked(r, on: NSScreen.main!, view: v); await nap(0.7); return (s, r)
    }
    private static func veilAlpha() -> String { NSApp.windows.filter { $0 is Veil && $0.isVisible }.map { String(format: "%.0f", $0.alphaValue) }.joined() }
    /// 自動捲到底：事件直接送給測試視窗，接出來的要和原稿一樣高、一樣的內容
    static func auto() async {
        Access.fake = ({ true }, { true }, {}, { false }); let was = NSEvent.mouseLocation; func pic(_ n: String) async { await snap(n, CGRect(x: 560, y: 180, width: 930, height: 620)) }
        guard let (s, r) = await framed(50) else { return }; let mid = CGPoint(x: r.midX, y: r.midY); var at = mid, sent = 0; Scroller.mouse = { at }
        Scroller.post = { sent += 1; s.scrollWheel(with: NSEvent(cgEvent: $0)!) }
        let doc = s.documentView!, t = Date(); Scroller.shared.toggleAuto(); await nap(0.9); say("auto \(Scroller.shared.auto), frame \(veilAlpha()) (want 1), bar and preview \(huds())"); await pic("auto-on")
        // 滑鼠移出去：暫停，不再送；移回來繼續
        at = CGPoint(x: r.maxX + 60, y: r.midY); await nap(0.2); let n = sent, y = s.contentView.bounds.minY; await nap(2.2); say("pointer out: paused \(Scroller.shared.paused), sent \(sent - n) (want 0), moved \(Int(s.contentView.bounds.minY - y)) (want 0), still going \(Scroller.shared.running)"); await pic("auto-paused")
        at = mid; for _ in 0..<400 where Shelf.shared.cards.isEmpty { await nap(0.05) }
        guard let g = Shelf.shared.cards.first?.item.image else { say("no long image"); return }
        say("auto done in \(String(format: "%.1f", Date().timeIntervalSince(t))) s, \(g.width)x\(g.height) want \(Int(r.width * 2))x\(Int(doc.frame.height * 2)), at the bottom \(abs(s.contentView.bounds.maxY - doc.frame.height) < 1)"); Pic.write(g, scale: 2, to: out.appending(path: "auto-result.png"))
        let b = doc.bitmapImageRepForCachingDisplay(in: doc.bounds)!; doc.cacheDisplay(in: doc.bounds, to: b); Pic.write(b.cgImage!, scale: 2, to: out.appending(path: "auto-want.png")); Shelf.shared.shutAll(); win.close(); await nap(0.3)
        // esc：停下，接好的留著，再按完成交得出來
        guard let (s2, _) = await framed(120) else { return }; Scroller.post = { s2.scrollWheel(with: NSEvent(cgEvent: $0)!) }; Scroller.shared.toggleAuto(); await nap(1); Scroller.shared.escape(); await nap(0.3); let y2 = s2.contentView.bounds.minY; await nap(0.3)
        say("esc: auto \(Scroller.shared.auto) (want false), running \(Scroller.shared.running) (want true), moved after \(Int(s2.contentView.bounds.minY - y2))"); Scroller.shared.escape(); say("esc again keeps it: running \(Scroller.shared.running) (want true)"); Scroller.shared.done(); await nap(0.8); say("half image \(Shelf.shared.cards.first?.item.image?.height ?? 0) (over 840, under \(Int(s2.documentView!.frame.height * 2)))"); Shelf.shared.shutAll(); win.close(); await nap(0.3)
        // 捲不動的地方：說一聲，不要把沒捲到的交出去
        _ = await framed(50); Scroller.post = { _ in }; Scroller.shared.toggleAuto(); await nap(2.6); say("stuck: auto \(Scroller.shared.auto) running \(Scroller.shared.running) cards \(Shelf.shared.cards.count) says \(Scroller.shared.note == T("scroll.byHand"))"); Scroller.shared.escape(); say("esc with nothing: running \(Scroller.shared.running) (want false)"); win.close(); await nap(0.3)
        // 真的滑鼠：每一個送出去的都在滑鼠現在的位置，拉不走它；移到別處也留在那裡
        guard let (s3, r3) = await framed(80) else { return }; Scroller.mouse = nil; var off = 0.0; Scroller.post = { e in let p = CGEvent(source: nil)!.location; off = max(off, hypot(p.x - e.location.x, p.y - e.location.y)); s3.scrollWheel(with: NSEvent(cgEvent: e)!) }
        Scroller.shared.toggleAuto(); await nap(0.6); let away = CGPoint(x: r3.maxX + 40, y: r3.minY + 30); CGWarpMouseCursorPosition(away); await nap(0.5); let p = CGEvent(source: nil)!.location
        say("real pointer: off by \(off) (want 0), stays where it was put \(hypot(p.x - away.x, p.y - away.y) < 40), paused \(Scroller.shared.paused)"); Scroller.shared.cancel(); win.close(); await nap(0.3)
        // 兩邊都放不下預覽：放在框裡，但不能拍進去
        guard let (s4, r4) = await framed(40, wide: true) else { return }; Scroller.mouse = { CGPoint(x: r4.midX, y: r4.midY) }; Scroller.post = { s4.scrollWheel(with: NSEvent(cgEvent: $0)!) }
        say("wide starts at \(s4.contentView.bounds.minY) (want 0), has a first picture \(Scroller.shared.gotOne)"); Scroller.shared.toggleAuto(); await nap(0.8); say("wide: bar and preview \(huds())"); await snap("auto-wide"); for _ in 0..<400 where Shelf.shared.cards.isEmpty { await nap(0.05) }
        if let g = Shelf.shared.cards.first?.item.image { let d = s4.documentView!, b = d.bitmapImageRepForCachingDisplay(in: d.bounds)!; d.cacheDisplay(in: d.bounds, to: b); Pic.write(g, scale: 2, to: out.appending(path: "wide-result.png")); Pic.write(b.cgImage!, scale: 2, to: out.appending(path: "wide-want.png")); say("wide image \(g.width)x\(g.height)") } else { say("no wide image") }
        Shelf.shared.shutAll(); win.close(); Scroller.post = nil; Scroller.mouse = nil; Access.fake = nil; CGWarpMouseCursorPosition(CGPoint(x: was.x, y: NSScreen.screens[0].frame.maxY - was.y))
    }
    /// 什麼都不假裝：真的查權限、真的送捲動、真的移滑鼠和按 esc。要有權限才跑得起來，GitHub 的 Mac 有
    static func real() async {
        let v = ProcessInfo.processInfo.operatingSystemVersion; say("macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion), can pick apps \(Access.each), page \(Access.page), screen \(CGPreflightScreenCaptureAccess()), allowed \(Access.ok(nil))")
        func at() -> CGPoint { CGEvent(source: nil)!.location }
        guard let (s, r) = await framed(80) else { return }; let doc = s.documentView!, t = Date(); Scroller.shared.toggleAuto(); await nap(0.7)
        say("scrolling: auto \(Scroller.shared.auto), moved \(Int(s.contentView.bounds.minY)), frame \(veilAlpha()) (want 1), pointer in the frame \(r.contains(at()))"); await snap("real-on")
        let away = CGPoint(x: r.maxX + 50, y: r.minY + 40); CGWarpMouseCursorPosition(away); await nap(0.4); let y = s.contentView.bounds.minY; await nap(1); say("pointer out: paused \(Scroller.shared.paused), moved \(Int(s.contentView.bounds.minY - y)) (want 0), pointer stays \(hypot(at().x - away.x, at().y - away.y) < 3)")
        CGWarpMouseCursorPosition(CGPoint(x: r.midX + 30, y: r.midY + 30)); for _ in 0..<400 where Shelf.shared.cards.isEmpty { await nap(0.05) }
        guard let g = Shelf.shared.cards.first?.item.image else { say("no long image"); return }
        say("done in \(String(format: "%.1f", Date().timeIntervalSince(t))) s, \(g.width)x\(g.height) want \(Int(r.width * (win.backingScaleFactor)))x\(Int(doc.frame.height * win.backingScaleFactor))"); Pic.write(g, scale: 2, to: out.appending(path: "real-result.png"))
        let b = doc.bitmapImageRepForCachingDisplay(in: doc.bounds)!; doc.cacheDisplay(in: doc.bounds, to: b); Pic.write(b.cgImage!, scale: 2, to: out.appending(path: "real-want.png")); Shelf.shared.shutAll(); win.close(); await nap(0.3)
        guard let (s2, _) = await framed(200) else { return }; Scroller.shared.toggleAuto(); await nap(0.8); for d in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: 53, keyDown: d)?.post(tap: .cghidEventTap) }; await nap(0.4); let y2 = s2.contentView.bounds.minY; await nap(0.5)
        say("esc key: auto \(Scroller.shared.auto) (want false), running \(Scroller.shared.running) (want true), moved \(Int(y2)), after \(Int(s2.contentView.bounds.minY - y2)) (want 0)"); Scroller.shared.cancel(); win.close(); await nap(0.2)
    }
    private static func huds() -> String { NSApp.windows.filter { $0 is Hud && $0.isVisible }.map { "\(Int($0.frame.width))x\(Int($0.frame.height)) alpha \(String(format: "%.0f", $0.alphaValue))" }.joined(separator: ", ") }
    /// 問權限的每一條路；系統的詢問視窗是假的
    static func allow() async {
        var yes = false, there = false, up = false, asked = 0; Access.fake = ({ yes }, { there }, { asked += 1 }, { up }); let was = NSEvent.mouseLocation
        func page() -> Bool { AccessWindow.window?.isVisible == true }; func go() { Scroller.shared.toggleAuto() }
        guard let (s, r) = await framed(30) else { return }; Scroller.mouse = { CGPoint(x: r.midX, y: r.midY) }; Scroller.post = { s.scrollWheel(with: NSEvent(cgEvent: $0)!) }
        go(); await nap(0.3); say("not in the list: page \(page()) (want true), asked \(asked) (want 0), veil \(veilAlpha()) (want 0)"); await snap("allow-page")
        AccessWindow.window?.close(); await nap(0.3); say("closed: running \(Scroller.shared.running), veil \(veilAlpha()) (want 1), auto \(Scroller.shared.auto)")
        // 在清單裡、設成每次先問
        there = true; go(); await nap(0.3); say("asking: \(asked) (want 1), page \(page()) (want false)"); up = true; await nap(0.4); say("dialog up: veil \(veilAlpha()) (want 0)"); up = false; await nap(1.5); say("said no: running \(Scroller.shared.running), veil \(veilAlpha()) (want 1), page \(page()) (want false), says \(Scroller.shared.note == T("scroll.byHand"))")
        go(); await nap(0.2); up = true; await nap(0.4); yes = true; await nap(0.3); say("yes but still on screen: auto \(Scroller.shared.auto) (want false)"); up = false; await nap(0.9); say("yes: auto \(Scroller.shared.auto), veil \(veilAlpha()) (want 1)")
        for _ in 0..<200 where Shelf.shared.cards.isEmpty { await nap(0.05) }; if let g = Shelf.shared.cards.first?.item.image { say("image \(g.height) want \(Int(s.documentView!.frame.height * 2))") } else { say("no image") }; Shelf.shared.shutAll(); win.close()
        // 在清單裡，但沒挑這個 App：系統不問，很快就換成自己的視窗
        yes = false; _ = await framed(30); let t = Date(); go(); while !page(), Date().timeIntervalSince(t) < 5 { await nap(0.02) }; say("another app: page after \(String(format: "%.1f", Date().timeIntervalSince(t))) s (under 1.5)"); AccessWindow.window?.close(); await nap(0.2)
        go(); await nap(0.2); Scroller.shared.cancel(); await nap(0.4); say("cancelled while asking: running \(Scroller.shared.running), windows \(veilAlpha().count) (want 0)"); win.close()
        // 兩種都帶去系統設定；加好了會自己變成下一步，之後的框要看得見
        for k in [AccessWindow.Pick.one, .all] {
            yes = false; there = false; _ = await framed(30); go(); await nap(0.3); AccessWindow.pressForTest(k); await nap(0.5); say("\(k): page \(page()), running \(Scroller.shared.running) (want false), step \(AccessWindow.stepForTest) (want 1)"); await snap("allow-\(k)")
            if k == .one { there = true } else { yes = true }; await nap(0.8); say("added: step \(AccessWindow.stepForTest) (want 2)"); AccessWindow.pressForTest(k); await nap(0.5); say("starts over: page \(page()) (want false), veil \(veilAlpha()) (want 1)"); Picker.shared.cancel(); win.close(); await nap(0.2)
            App.shared.take(.area); await nap(0.3); say("plain shot afterwards: veil \(veilAlpha()) (want 1)"); Picker.shared.cancel(); await nap(0.2)
        }
        // 舊系統：只有「允許所有 App」一條路，不會請系統問
        Access.old = true; yes = false; there = false; let n = asked; _ = await framed(30); go(); await nap(0.4); say("older macOS: page \(page()) (want true), asked \(asked - n) (want 0), page name \(Access.page)"); await snap("allow-old"); AccessWindow.pressForTest(.all); await nap(0.5); await snap("allow-old-steps"); yes = true; await nap(0.8); say("switched on: step \(AccessWindow.stepForTest) (want 2)"); AccessWindow.pressForTest(.all); await nap(0.5); say("starts over: veil \(veilAlpha()) (want 1)"); Picker.shared.cancel(); win.close(); Access.old = false
        Scroller.post = nil; Scroller.mouse = nil; Access.fake = nil; CGWarpMouseCursorPosition(CGPoint(x: was.x, y: NSScreen.screens[0].frame.maxY - was.y))
    }
    static func record() async {
        let s = stage(200); await nap(0.3); Prefs.d.set(false, forKey: "gif"); Prefs.d.set(ProcessInfo.processInfo.environment["NYANSHOT_AUDIO"] != nil, forKey: "audio")
        for gif in [false, true] {
            Prefs.d.set(gif, forKey: "gif"); App.shared.take(.record); await nap(0.3); guard let v = veil() else { return }
            let f = win.convertToScreen(s.frame), r = CGRect(x: f.minX, y: NSScreen.main!.frame.maxY - f.maxY, width: f.width, height: f.height); v.choose(r); Picker.shared.picked(r, on: NSScreen.main!, view: v)
            for _ in 0..<40 where !Recorder.shared.running { await nap(0.05) }; let t = Date(); var y: CGFloat = 0, held = 0.0
            for i in 0..<90 { y += 4; s.contentView.scroll(to: NSPoint(x: 0, y: y)); await nap(0.016); if i == 40, !gif { await snap("record-live"); let h = Date(); Recorder.shared.toggle(); await nap(1.5); Recorder.shared.toggle(); held = Date().timeIntervalSince(h) } }
            if !gif { let x = await press(true); say("right click while recording: opened \(x.opened) (want true), stuck \(x.stuck) (want false), still recording \(Recorder.shared.running) (want true)") }
            await nap(0.8); let want = Date().timeIntervalSince(t) - held; if gif { Recorder.shared.stop() } else { let x = await press(false); say("left click while recording: opened \(x.opened) (want false), stuck \(x.stuck) (want false), still recording \(Recorder.shared.running) (want false)") }; for _ in 0..<80 where Shelf.shared.cards.last?.item.kind != (gif ? .gif : .video) { await nap(0.1) }; await nap(gif ? 0.8 : 0.4)
            guard let c = Shelf.shared.cards.last?.item else { say("no recording"); return }; let n = (try? FileManager.default.attributesOfItem(atPath: c.file.path)[.size] as? Int) ?? 0
            say("\(gif ? "gif" : "mp4") \(String(format: "%.2f", c.seconds)) s want \(String(format: "%.2f", want)) size \(n / 1024) KB"); try? FileManager.default.removeItem(at: out.appending(path: gif ? "rec.gif" : "rec.mp4")); try? FileManager.default.copyItem(at: c.file, to: out.appending(path: gif ? "rec.gif" : "rec.mp4")); await snap("record-card-\(gif)", CGRect(x: 0, y: 600, width: 420, height: 382))
            if !gif { do { let u = try await Movie.cut(c.file, CMTimeRange(start: CMTime(seconds: 0.5, preferredTimescale: 600), end: CMTime(seconds: 1.5, preferredTimescale: 600))); say("cut \(try await AVURLAsset(url: u).load(.duration).seconds)") } catch { say("cut failed \(error)") }
                Shelf.shared.cards.last?.act(.edit); await nap(1.6); await snap("trim"); Trimmer.open.first?.closeForTest(); await nap(0.4) }
        }
        Shelf.shared.shutAll(); win.close(); await nap(0.3)
    }
    /// 系統數到有人按了、我們卻沒收到：要補得回來，而且不會多做一次
    static func lost() async {
        let k = Safety.shared, real = k.presses; say("system counter readable \(real() > 0)")
        let st = stage(), c = win.convertToScreen(st.frame), p = NSPoint(x: c.midX, y: c.midY); await nap(0.4)
        var n: UInt32 = 5, down = false, at = p, shots = 0; k.presses = { n }; k.pressed = { down }; k.mouse = { at }; let old = Picker.shared.onWindow; Picker.shared.onWindow = { old($0, $1); shots += 1 }
        App.shared.take(.window); await nap(0.1); let v = veil()!, H = NSScreen.main!.frame.height; for q in [NSPoint(x: 756, y: H - 200), p] { say("click at \(Int(q.x)),\(Int(H - q.y)) goes to us \(NSWindow.windowNumber(at: q, belowWindowWithWindowNumber: 0) == v.window!.windowNumber)") }
        n += 1; let t = CACurrentMediaTime(); while Shelf.shared.cards.isEmpty, CACurrentMediaTime() - t < 2 { await nap(0.005) }
        say("lost window click: shots \(shots) (want 1) card after \(Int((CACurrentMediaTime() - t) * 1000)) ms \(Shelf.shared.cards.first?.item.image.map { "\($0.width)x\($0.height)" } ?? "none")"); Shelf.shared.shutAll(); await nap(0.4)
        // 收得到的時候不要多做
        App.shared.take(.window); await nap(0.05); func ev(_ t: NSEvent.EventType, _ q: NSPoint) -> NSEvent { NSEvent.mouseEvent(with: t, location: v.window!.convertPoint(fromScreen: q), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: v.window!.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
        v.mouseMoved(with: ev(.mouseMoved, p)); n += 1; NSApp.postEvent(ev(.leftMouseDown, p), atStart: false); NSApp.postEvent(ev(.leftMouseUp, p), atStart: false); await nap(0.8); say("normal click: shots \(shots) (want 2) cards \(Shelf.shared.cards.count) (want 1)"); Shelf.shared.shutAll(); await nap(0.4)
        // 區域：從按下一路跟到放開
        App.shared.take(.area); await nap(0.05); at = NSPoint(x: c.minX + 40, y: c.maxY - 40); n += 1; down = true; await nap(0.1)
        for i in 1...20 { at = NSPoint(x: c.minX + 40 + CGFloat(i) * 15, y: c.maxY - 40 - CGFloat(i) * 10); await nap(0.012) }; await nap(0.05); down = false; await nap(0.7)
        say("lost area drag: cards \(Shelf.shared.cards.count) (want 1) \(Shelf.shared.cards.first?.item.image.map { "\($0.width)x\($0.height)" } ?? "none") (want 600x400)"); Shelf.shared.shutAll(); await nap(0.4)
        // 區域：沒補到就點一下，不能卡住
        App.shared.take(.area); await nap(0.05); n += 1; await nap(0.3); say("lost plain click in area: still choosing \(Picker.shared.kind != nil) cards \(Shelf.shared.cards.count) (want 0)"); Picker.shared.cancel()
        Picker.shared.onWindow = old; win.close()
    }
    /// 把剪貼簿貼在畫面上
    static func pins() async {
        let b = NSPasteboard(name: .init("nyanshot.test")); func clear() { b.clearContents() }; Prefs.d.set(0, forKey: "cat"); let H = NSScreen.main!.frame.height
        func shot(_ n: String) async { await nap(0.45); guard let f = Pin.all.last?.frame else { return }; await snap(n, CGRect(x: f.minX - 12, y: H - f.maxY - 12, width: f.width + 24, height: f.height + 24)) }
        let doc = lines(30); doc.appearance = NSAppearance(named: .aqua); let r = doc.bitmapImageRepForCachingDisplay(in: doc.bounds)!; doc.cacheDisplay(in: doc.bounds, to: r); let img = r.cgImage!.cropping(to: CGRect(x: 0, y: 0, width: 800, height: 460))!
        clear(); say("empty → \(Pin.paste(b))")
        clear(); let m = NSMutableData(), d = CGImageDestinationCreateWithData(m, "public.png" as CFString, 1, nil)!; CGImageDestinationAddImage(d, img, [kCGImagePropertyDPIWidth: 144, kCGImagePropertyDPIHeight: 144] as CFDictionary); CGImageDestinationFinalize(d); b.setData(m as Data, forType: .png)
        say("image → \(Pin.paste(b)) \(Pin.all.last!.frame.size) cat \(Pin.all.last!.cat)"); await shot("pin-image"); Pin.all.last!.contentView!.mouseEntered(with: NSEvent()); await shot("pin-image-on")
        clear(); b.setString("買貓砂\n剪指甲\n下午三點看獸醫，記得帶健康手冊和上次的驗血報告", forType: .string); say("text → \(Pin.paste(b)) \(Pin.all.last!.frame.size) cat \(Pin.all.last!.cat)"); await shot("pin-text")
        clear(); b.setString("喵", forType: .string); say("short → \(Pin.paste(b)) \(Pin.all.last!.frame.size) cat \(Pin.all.last!.cat)"); await shot("pin-short")
        clear(); b.setString((1...300).map { "第 \($0) 行，貓在窗台上打盹。" }.joined(separator: "\n"), forType: .string); say("long → \(Pin.paste(b)) \(Pin.all.last!.frame.size) inside \(NSScreen.main!.visibleFrame.contains(Pin.all.last!.frame))"); await shot("pin-long")
        let u = out.appending(path: "pin file.png"); Pic.write(img, scale: 2, to: u); clear(); b.writeObjects([u as NSURL]); say("file → \(Pin.paste(b)) \(Pin.all.last!.frame.size) cat \(Pin.all.last!.cat)"); await shot("pin-file")
        let z = Pin.all.last!.frame.size; Pin.all.last!.zoomBy(1.5); say("bigger \(z) → \(Pin.all.last!.frame.size)"); await shot("pin-big"); Pin.all.last!.swap(); say("next cat \(Pin.all.last!.cat)"); await shot("pin-next")
        clear(); b.setString("secret", forType: .string); b.setData(Data(), forType: .init("org.nspasteboard.ConcealedType")); say("password → \(Pin.paste(b)) (want false)")
        Prefs.d.set(false, forKey: "pinCat"); clear(); b.setData(m as Data, forType: .png); say("plain → \(Pin.paste(b)) \(Pin.all.last!.frame.size) (want 400x230)"); await shot("pin-plain"); Prefs.d.set(true, forKey: "pinCat")
        let places = Set(Pin.all.map { "\($0.frame.origin)" }); say("pins \(Pin.all.count) at \(places.count) places"); Pin.all.last!.shutAll(); say("left \(Pin.all.count)")
        // 縮圖輪流換貓，釘上去還是同一隻
        Prefs.d.set(0, forKey: "cat"); for _ in 0..<4 { Shelf.shared.add(Item(image: img, scale: 2)); await nap(0.25) }; await nap(0.6); await snap("cards-cats", CGRect(x: 0, y: 200, width: 252, height: H - 200))
        let c = Shelf.shared.cards[2], k = c.item.cat; c.act(.pin); say("card cat \(k) pinned \(Pin.all.last!.cat)"); Pin.all.last!.shutAll(); Shelf.shared.shutAll(); await nap(0.3); b.releaseGlobally()
    }
    /// 授權視窗開著時收到系統的結束：先開一個新的再走。沒有授權視窗、或是登出，就直接結束（用 AGAIN 選情況）
    static func again() async {
        let how = ProcessInfo.processInfo.environment["AGAIN"] ?? "permission"; try? FileManager.default.removeItem(at: out.appending(path: "again"))
        if how != "plain" { Welcome.show(); await nap(0.5) }; say("\(how): \(getpid()) window \(Welcome.showing), quitting")
        let e = NSAppleEventDescriptor(eventClass: kCoreEventClass, eventID: kAEQuitApplication, targetDescriptor: .currentProcess(), returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        if how == "logout" { e.setAttribute(NSAppleEventDescriptor(enumCode: OSType(kAELogOut)), forKeyword: AEKeyword(kAEQuitReason)) }
        if how != "outside" { _ = try? e.sendEvent(options: .noReply, timeout: 5) }; await nap(8); say("still here after 8 s")
    }
    /// 選單裡有哪些是系統自己加的（應該沒有聽寫和表情符號）
    static func asks() async {
        let r = lines(8), b = r.bitmapImageRepForCachingDisplay(in: r.bounds)!; r.cacheDisplay(in: r.bounds, to: b); let t = Item(image: b.cgImage!, scale: 2); t.home = NSScreen.main!
        Editor.open(t); await nap(0.8); for m in NSApp.mainMenu!.items { m.submenu?.update() }
        _ = NSApp.mainMenu!.performKeyEquivalent(with: NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [.command, .option, .control], timestamp: 0, windowNumber: 0, context: nil, characters: "9", charactersIgnoringModifiers: "9", isARepeat: false, keyCode: 25)!); await nap(0.5)
        for m in NSApp.mainMenu!.items { say("menu \(m.submenu?.title ?? "?"): " + (m.submenu?.items ?? []).map { $0.isSeparatorItem ? "—" : $0.title + ($0.action.map { [" startDictation:", " orderFrontCharacterPalette:"].contains(" \($0)") ? "（系統加的 \($0)）" : "" } ?? "") }.joined(separator: "、")) }
        Editor.open.forEach { $0.window.close() }; await nap(0.3); while let c = Shelf.shared.cards.last { Shelf.shared.shut(c, keep: false) }
    }
    /// 暫存自動清：超過一天才清，還用得到的不動，開著也會自己清
    static func tidy() async {
        let fm = FileManager.default, r = lines(8), b = r.bitmapImageRepForCachingDisplay(in: r.bounds)!; r.cacheDisplay(in: r.bounds, to: b); let img = b.cgImage!
        func make(_ hours: Double) -> Item { let t = Item(image: img, scale: 2); t.home = NSScreen.main!; let u = t.file.deletingLastPathComponent(); try? fm.setAttributes([.creationDate: Date(timeIntervalSinceNow: -hours * 3600)], ofItemAtPath: u.path); return t }
        func there(_ t: Item) -> Bool { fm.fileExists(atPath: t.url.path) }
        let old = make(25), new = make(23), shown = make(30), hidden = make(30), recent = make(2), edited = make(30), other = Item.cache.appending(path: "別的檔案.txt"); try? Data("x".utf8).write(to: other)
        for t in [shown, hidden, recent] { Shelf.shared.add(t) }; await nap(0.4); Editor.open(edited); await nap(0.5)
        for t in [hidden, recent] { Shelf.shared.shut(Shelf.shared.card(of: t)!) }; await nap(0.3); say("cache \(Item.cache.path)"); say("closed before \(Shelf.shared.closed.count) (want 2)")
        Item.sweep(); say("25 h gone \(!there(old)), 23 h kept \(there(new)), on screen kept \(there(shown)), being edited kept \(there(edited)), closed 30 h gone \(!there(hidden)), closed 2 h kept \(there(recent)), unknown file kept \(fm.fileExists(atPath: other.path))")
        say("closed after \(Shelf.shared.closed.count) (want 1)"); Shelf.shared.reopen(); await nap(0.5); say("reopened the recent one \(Shelf.shared.cards.last?.item === recent) image \(recent.image != nil)")
        let late = make(26); Item.tidy(every: 0.6); say("tidy at once \(!there(late))"); let later = make(26); say("made another \(there(later))"); await nap(1.4); say("cleaned by itself while running \(!there(later))"); Item.tidy()
        Editor.open.forEach { $0.window.close() }; await nap(0.3); while let c = Shelf.shared.cards.last { Shelf.shared.shut(c, keep: false) }; try? fm.removeItem(at: other)
    }
    // MARK: 四種語言

    static func speak(_ l: Lang) { Prefs.d.set(l.rawValue, forKey: "lang"); App.shared.speak() }
    /// 不放上螢幕，直接畫成圖
    private static func draw(_ v: NSView, dark: Bool = false) async -> NSImage {
        let w = NSWindow(contentRect: CGRect(x: -9000, y: -9000, width: 10, height: 10), styleMask: .borderless, backing: .buffered, defer: false); w.isReleasedWhenClosed = false; w.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        w.contentView = v; w.setContentSize(v.fittingSize); await nap(0.08); v.layoutSubtreeIfNeeded()
        let b = v.bitmapImageRepForCachingDisplay(in: v.bounds)!; v.cacheDisplay(in: v.bounds, to: b); let i = NSImage(size: v.bounds.size); i.addRepresentation(b); return i
    }
    private static func sheet(_ l: [NSImage], wide: CGFloat, _ name: String) {
        var x: CGFloat = 12, y: CGFloat = 12, row: CGFloat = 0, at: [CGPoint] = []
        for i in l { if x + i.size.width > wide { x = 12; y += row + 12; row = 0 }; at.append(CGPoint(x: x, y: y)); x += i.size.width + 12; row = max(row, i.size.height) }
        let h = y + row + 12, out = NSImage(size: CGSize(width: wide, height: h), flipped: true) { r in NSColor(white: 0.8, alpha: 1).setFill(); r.fill(); for (i, p) in zip(l, at) { NSColor.windowBackgroundColor.setFill(); CGRect(origin: p, size: i.size).fill(); i.draw(in: CGRect(origin: p, size: i.size), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil) }; return true }
        if let t = out.tiffRepresentation, let b = NSBitmapImageRep(data: t), let d = b.representation(using: .png, properties: [:]) { try? d.write(to: Self.out.appending(path: name + ".png")) }
    }
    /// 設定、控制列、長截圖那條、授權視窗，每種語言各一張
    static func looks() async {
        let old = Prefs.d.string(forKey: "lang")
        for l in Lang.allCases {
            speak(l); var a: [NSImage] = [], b: [NSImage] = []
            for t in SettingsWindow.Tab.allCases { let at = SettingsWindow.Where(); at.tab = t; let i = await draw(NSHostingView(rootView: SettingsView(at: at) { _ in }.fixedSize())); a.append(i); if i.size.width > SettingsWindow.wide + 1 { say("\(l) \(t) is \(i.size.width) wide") } }
            for k in [Picker.Kind.all, .record, .scroll, .timer] { let m = BarModel(); m.kind = k; m.size = CGSize(width: 1280, height: 720); let i = await draw(NSHostingView(rootView: BarView(m: m).background(Color(white: 0.15))), dark: true); b.append(i); say("\(l.rawValue) bar \(k) \(Int(i.size.width))") }
            for s in ["hint", "fast", "full", "byHand"] { b.append(await draw(Scroller.shared.barForTest(T("scroll.\(s)")), dark: true)) }; for o in [false, true] { b.append(await draw(Scroller.shared.barForTest("1120 × 3592", on: true, out: o), dark: true)) }; _ = Scroller.shared.barForTest("")
            b.append(await draw(Welcome.pageForTest())); var c: [NSImage] = []; for d in [false, true] { for o in [false, true] { Access.old = o; for n in 0...2 { c.append(await draw(AccessWindow.pageForTest(n, "Safari"), dark: d)) }; if !o { c.append(await draw(AccessWindow.pageForTest(1, "Safari", one: true), dark: d)) } }; Access.old = false }; sheet(c, wide: 1200, "allow-\(l.rawValue)"); sheet(a, wide: 1280, "settings-\(l.rawValue)"); sheet(b, wide: 1280, "bars-\(l.rawValue)")
        }
        Prefs.d.set(old, forKey: "lang"); App.shared.speak()
    }
    /// 會在畫面上出現的：縮圖上的按鈕、標註視窗、選單，邊開邊換語言
    static func wordsOnScreen() async {
        let old = Prefs.d.string(forKey: "lang"), r = lines(8), b = r.bitmapImageRepForCachingDisplay(in: r.bounds)!; r.cacheDisplay(in: r.bounds, to: b)
        func item() -> Item { let t = Item(image: b.cgImage!, scale: 2); t.home = NSScreen.main!; return t }
        speak(.tw); let kept = item(); Shelf.shared.add(kept); await nap(0.5); Editor.open(item()); await nap(0.8); let e = Editor.open[0]
        for l in Lang.allCases {
            speak(l); await nap(0.3); let c = Shelf.shared.card(of: kept)!
            func labels(_ v: NSView) -> [String] { v.subviews.flatMap { ($0 as? Knob)?.accessibilityLabel().map { [$0] } ?? labels($0) } }
            for k in c.contentView!.subviews.flatMap(\.subviews).compactMap({ $0 as? Knob }) { for t in k.subviews.compactMap({ $0 as? NSTextField }) where t.frame.width > k.frame.width - 10 { say("\(l) button too narrow: \(t.stringValue)") } }
            say("\(l.rawValue) card: \(labels(c.contentView!).joined(separator: "、")) | window: \(e.window.title) | file: \(item().url.lastPathComponent) | folder: \(Prefs.folderName) | menus: \(NSApp.mainMenu!.items.map { $0.submenu!.title }.joined(separator: "、"))")
            c.contentView!.mouseEntered(with: NSEvent.enterExitEvent(with: .mouseEntered, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: c.windowNumber, context: nil, eventNumber: 0, trackingNumber: 0, userData: nil)!); await nap(0.3)
            await snap("screen-\(l.rawValue)")
            App.shared.menuNeedsUpdate(App.shared.menuForTest); func drag(_ v: NSView) -> [String] { v.subviews.flatMap { (($0 as? NSTextField)?.stringValue).map { $0.hasPrefix("⠿") ? [$0] : [] } ?? drag($0) } }; say("  drag: \(drag(e.window.contentView!)) (want \(T("ed.drag")))"); say("  menu: " + App.shared.menuForTest.items.map { $0.isSeparatorItem ? "—" : $0.title }.joined(separator: "、"))
        }
        e.window.close(); await nap(0.3); while let c = Shelf.shared.cards.last { Shelf.shared.shut(c, keep: false) }; Prefs.d.set(old, forKey: "lang"); App.shared.speak()
    }
    /// 點縮圖：空白處＝編輯；按鈕邊緣、貓頭那條、剛滑出來、點兩下
    static func tap() async {
        let doc = lines(24), r = doc.bitmapImageRepForCachingDisplay(in: doc.bounds)!; doc.cacheDisplay(in: doc.bounds, to: r); let img = r.cgImage!.cropping(to: CGRect(x: 0, y: 0, width: 900, height: 560))!, flat = r.cgImage!.cropping(to: CGRect(x: 0, y: 0, width: 1120, height: 100))!, H = NSScreen.main!.frame.height
        func ev(_ c: Card, _ t: NSEvent.EventType, _ q: NSPoint, _ n: Int = 1) -> NSEvent { NSEvent.mouseEvent(with: t, location: q, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: c.windowNumber, context: nil, eventNumber: 0, clickCount: n, pressure: 1)! }
        func press(_ c: Card, _ q: NSPoint, jitter: CGFloat = 0, _ n: Int = 1) { c.sendEvent(ev(c, .leftMouseDown, q, n)); let z = NSPoint(x: q.x + jitter, y: q.y); if jitter > 0 { c.sendEvent(ev(c, .leftMouseDragged, z)) }; c.sendEvent(ev(c, .leftMouseUp, z, n)) }
        func card(_ i: CGImage, wait: Double = 0.7) async -> Card { let t = Item(image: i, scale: 2); t.home = NSScreen.main!; Shelf.shared.add(t); let c = Shelf.shared.cards.last!; await nap(wait); c.contentView!.mouseEntered(with: ev(c, .mouseMoved, NSPoint(x: 5, y: 5))); await nap(0.25); return c }
        func close() async { Editor.open.forEach { $0.window.close() }; await nap(0.25); while let c = Shelf.shared.cards.last { Shelf.shared.shut(c, keep: false) }; await nap(0.3) }
        func shot(_ c: Card, _ n: String) async { await snap("tap-" + n, CGRect(x: 0, y: H - c.frame.maxY - 12, width: 252, height: c.frame.height + 24)) }
        var c = await card(img); let v = c.contentView!, hood = v.subviews.first { !$0.subviews.isEmpty && $0.subviews.contains { $0 is Knob } }!, k = hood.subviews.compactMap { $0 as? Knob }.map { v.convert($0.frame, from: hood) }, copy = k[0], save = k[1], shut = k[2]
        let gone: [(String, NSPoint)] = [("3 pt under save", NSPoint(x: save.midX, y: save.minY - 3)), ("between copy and save", NSPoint(x: copy.midX, y: (copy.minY + save.maxY) / 2)), ("3 pt left of copy", NSPoint(x: copy.minX - 3, y: copy.midY)), ("3 pt from close", NSPoint(x: shut.maxX + 3, y: shut.midY)), ("cat strip", NSPoint(x: 90, y: v.bounds.height - Note.ear - 8)), ("cat head", NSPoint(x: 24, y: v.bounds.height - 20)), ("paper edge", NSPoint(x: 2, y: 60))]
        for (n, q) in gone { press(c, q); await nap(0.05); say("\(n): editors \(Editor.open.count) cards \(Shelf.shared.cards.count) (want 0, 1)") }
        let blank = NSPoint(x: save.midX, y: save.minY - 14); c.sendEvent(ev(c, .mouseMoved, blank)); v.mouseMoved(with: ev(c, .mouseMoved, blank)); await nap(0.2); await shot(c, "blank"); v.mouseMoved(with: ev(c, .mouseMoved, NSPoint(x: copy.midX, y: copy.midY))); await nap(0.2); await shot(c, "button")
        for (n, j, twice) in [("one click", 0, false), ("click with 3 pt of shake", 3, false), ("double click", 0, true)] as [(String, CGFloat, Bool)] {
            if n != "one click" { c = await card(img) }; press(c, blank, jitter: j); if twice { press(c, blank, 2) }; await nap(0.7); say("\(n): editors \(Editor.open.count) (want 1) image \(Editor.open.first.map { _ in "open" } ?? "none") cards \(Shelf.shared.cards.count) (want 0)"); await close()
        }
        c = await card(img); press(c, NSPoint(x: copy.midX, y: copy.midY)); await nap(0.3); say("copy: editors \(Editor.open.count) cards \(Shelf.shared.cards.count) (want 0, 0)"); await close()
        c = await card(img, wait: 0); say("just appeared, \(Int((CACurrentMediaTime() - c.born) * 1000)) ms"); press(c, blank); await nap(0.2); say("early click: editors \(Editor.open.count) cards \(Shelf.shared.cards.count) (want 0, 1)"); await nap(0.3); press(c, blank); await nap(0.5); say("later click: editors \(Editor.open.count) (want 1)"); await close()
        c = await card(img); c.busy = "…"; press(c, blank); await nap(0.2); say("busy: editors \(Editor.open.count) (want 0)"); c.busy = nil; await close()
        c = await card(flat); await shot(c, "flat"); press(c, NSPoint(x: 9, y: Note.edge + 20)); await nap(0.5); say("flat card, left end: editors \(Editor.open.count) (want 1)"); await close()
        // 六隻貓：左邊空白處（畫筆亮），右邊停在「拷貝」
        for k in Note.Cat.allCases {
            let t = Item(image: img, scale: 2); t.cat = k; t.home = NSScreen.main!; Shelf.shared.add(t); c = Shelf.shared.cards.last!; await nap(0.5); let v = c.contentView!; v.mouseEntered(with: ev(c, .mouseMoved, blank)); await nap(0.2); await shot(c, "cat\(k.rawValue)a")
            v.mouseMoved(with: ev(c, .mouseMoved, NSPoint(x: copy.midX, y: copy.midY))); let b = v.subviews.flatMap(\.subviews).first { $0 is Knob }!; b.mouseEntered(with: ev(c, .mouseMoved, blank)); await nap(0.1); await shot(c, "cat\(k.rawValue)b"); await close()
        }
        say("left \(Shelf.shared.cards.count) \(Editor.open.count)")
    }
    /// 按著腳印滑，重複很多次，每一步都記
    static func paws() async {
        let doc = lines(12), r = doc.bitmapImageRepForCachingDisplay(in: doc.bounds)!; doc.cacheDisplay(in: doc.bounds, to: r); let img = r.cgImage!.cropping(to: CGRect(x: 0, y: 0, width: 800, height: 300))!; var bad = 0, all = 0
        for bare in [false, true] {
            Prefs.d.set(!bare, forKey: "pinCat"); Pin.show(img, scale: 2, on: NSScreen.main!, cat: .grey); await nap(0.5); let p = Pin.all.last!, v = p.contentView!; let bar = v.subviews.first { "\(type(of: $0))".contains("Dimmer") }!
            func ev(_ t: NSEvent.EventType, _ i: Int) -> NSEvent { NSEvent.mouseEvent(with: t, location: NSPoint(x: bar.frame.midX + CGFloat(i - 2) * 13.6, y: bar.frame.midY), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: p.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
            for gap in [0.0, 0.012] { for n in 0..<12 {
                v.mouseEntered(with: NSEvent()); if n % 3 == 0 { await nap(0.2) }
                var got = [String](); func note() { got.append(String(format: "%.1f", p.alphaValue)) }
                p.sendEvent(ev(.leftMouseDown, 4)); note(); for i in [3, 2, 1, 0, -4] { p.sendEvent(ev(.leftMouseDragged, i)); if gap > 0 { await nap(gap) }; note() }; p.sendEvent(ev(.leftMouseUp, -4)); all += 1
                if got != ["1.0", "0.8", "0.6", "0.4", "0.2", "0.2"] { bad += 1; say("bare \(bare) gap \(gap) #\(n) bar alpha \(String(format: "%.2f", bar.alphaValue)) hidden \(bar.isHidden) real mouse \(p.frame.contains(NSEvent.mouseLocation)): \(got)") }
                p.clear(1)
            } }; p.shut()
        }
        say("paw drags \(all), wrong \(bad)"); Prefs.d.set(true, forKey: "pinCat")
    }
    /// 釘著的圖：捲動、兩指、拖角落、滑桿、點貓頭
    static func pinui() async {
        let doc = lines(30); doc.appearance = NSAppearance(named: .aqua); let r = doc.bitmapImageRepForCachingDisplay(in: doc.bounds)!; doc.cacheDisplay(in: doc.bounds, to: r); let img = r.cgImage!.cropping(to: CGRect(x: 0, y: 0, width: 800, height: 460))!
        let S = NSScreen.main!, H = S.frame.height; var at = NSPoint(x: 5, y: 5); Pin.mouse = { at }
        for (n, bare) in [("note", false), ("plain", true)] {
            Prefs.d.set(!bare, forKey: "pinCat"); Pin.show(img, scale: 2, on: S, cat: .orange); await nap(0.8); let p = Pin.all.last!, v = p.contentView!
            func shot(_ s: String) async { let f = p.frame; await snap("ui-\(n)-\(s)", CGRect(x: f.minX - 14, y: H - f.maxY - 14, width: f.width + 28, height: f.height + 28)) }
            func ev(_ t: NSEvent.EventType, _ q: NSPoint, _ c: Int = 1) -> NSEvent { NSEvent.mouseEvent(with: t, location: q, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: p.windowNumber, context: nil, eventNumber: 0, clickCount: c, pressure: 1)! }
            func wheel(_ d: Int32, _ f: CGEventFlags = []) { let c = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: d, wheel2: 0, wheel3: 0)!; c.location = CGPoint(x: p.frame.midX, y: H - p.frame.midY); c.flags = f; v.scrollWheel(with: NSEvent(cgEvent: c)!) }
            v.mouseEntered(with: NSEvent()); await nap(0.3); await shot("over")
            // 交給視窗自己分派（座標換成視窗裡的位置），不直接呼叫縮放
            do { let c = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: 40, wheel2: 0, wheel3: 0)!; c.location = CGPoint(x: p.frame.width / 2, y: H - p.frame.height / 2); let e = NSEvent(cgEvent: c)!, o = p.frame.size; p.sendEvent(e); say("\(n) scroll through the window at \(e.locationInWindow): \(o) → \(p.frame.size)"); p.real(); await nap(1) }
            let a = p.frame; for _ in 0..<10 { wheel(20) }; say("\(n) scroll up \(a.size) → \(p.frame.size)"); await nap(0.1); await shot("zooming"); for _ in 0..<20 { wheel(-20) }; say("\(n) scroll down → \(p.frame.size)"); p.real(); say("\(n) real size \(p.frame.size) (want \(a.size))")
            for _ in 0..<5 { wheel(-20, .maskAlternate) }; say("\(n) option scroll alpha \(String(format: "%.2f", p.alphaValue)) (want 0.60)"); p.clear(1)
            // 拖右下角，左上角不動
            for (name, q, d) in [("bottom right", NSPoint(x: p.frame.width - 3, y: 3), NSPoint(x: 120, y: -70)), ("left edge", NSPoint(x: 2, y: 100), NSPoint(x: -80, y: 0)), ("bottom right back", NSPoint(x: 0, y: 0), NSPoint(x: -300, y: 170))] {
                let f = p.frame, s = name == "bottom right back" ? NSPoint(x: f.width - 3, y: 3) : q; at = p.convertPoint(toScreen: s); let o = at; p.sendEvent(ev(.leftMouseDown, s)); for i in 1...10 { at = NSPoint(x: o.x + d.x * CGFloat(i) / 10, y: o.y + d.y * CGFloat(i) / 10); p.sendEvent(ev(.leftMouseDragged, s)); await nap(0.01) }; p.sendEvent(ev(.leftMouseUp, s))
                let g = p.frame; say("\(n) drag \(name): \(f.size) → \(g.size); top kept \(abs(g.maxY - f.maxY) < 1) left kept \(abs(g.minX - f.minX) < 1) right kept \(abs(g.maxX - f.maxX) < 1)")
            }
            p.real(); await nap(1); v.mouseEntered(with: NSEvent()); await nap(0.25)
            // 腳印：一個個點、按著滑過去
            let bar = v.subviews.first { "\(type(of: $0))".contains("Dimmer") }!; func paw(_ i: Int) -> NSPoint { NSPoint(x: bar.frame.midX + CGFloat(i - 2) * 13.6, y: bar.frame.midY) }
            var got = [String](); for i in 0..<5 { p.sendEvent(ev(.leftMouseDown, paw(i))); p.sendEvent(ev(.leftMouseUp, paw(i))); got.append(String(format: "%.1f", p.alphaValue)) }; say("\(n) paws clicked \(got) (want 0.2 0.4 0.6 0.8 1.0)")
            p.sendEvent(ev(.leftMouseDown, paw(4))); for i in [3, 2, 1, 0] { p.sendEvent(ev(.leftMouseDragged, paw(i))) }; p.sendEvent(ev(.leftMouseDragged, NSPoint(x: bar.frame.minX - 60, y: 40))); let low = p.alphaValue; p.sendEvent(ev(.leftMouseDragged, paw(2))); p.sendEvent(ev(.leftMouseUp, paw(2))); say("\(n) paws dragged down to \(String(format: "%.1f", low)) then \(String(format: "%.1f", p.alphaValue)) (want 0.2, 0.6)"); await nap(0.4); await shot("dim"); p.clear(1); await nap(1)
            // 收起來、展開
            let b = p.frame; if bare { p.fold() } else { let h = NSPoint(x: 24, y: b.height - 20); p.sendEvent(ev(.leftMouseDown, h)); p.sendEvent(ev(.leftMouseUp, h)) }; await nap(0.1); await shot("folding"); await nap(1); say("\(n) folded \(p.small) \(p.frame.size) head stayed put \(p.frame.minX + 2 == b.minX && p.frame.minY + 24 == b.maxY - Note.ear)"); await shot("small"); await snap("ui-\(n)-headsmall", CGRect(x: b.minX - 6, y: H - b.maxY - 6, width: 70, height: 60))
            let c = NSPoint(x: 25, y: 20); p.sendEvent(ev(.leftMouseDown, c)); p.sendEvent(ev(.leftMouseUp, c)); await nap(0.7); say("\(n) opened \(!p.small) back to \(p.frame == b)"); await shot("open"); await nap(0.4); await snap("ui-\(n)-headopen", CGRect(x: b.minX - 6, y: H - b.maxY - 6, width: 70, height: 60))
            // 收到右下角再展開：要留在螢幕裡，再收回原位
            p.fold(); await nap(0.5); let e = NSPoint(x: S.visibleFrame.maxX - 90, y: S.visibleFrame.minY + 20); p.setFrameOrigin(e); let was = p.frame; p.fold(); await nap(0.5); say("\(n) opened in the corner, inside \(S.visibleFrame.contains(p.frame))"); p.fold(); await nap(0.5); say("\(n) folded back to the corner \(p.frame == was)")
            p.fold(); await nap(0.5); p.sendEvent(ev(.leftMouseDown, NSPoint(x: 200, y: 100), 2)); await nap(0.5); say("\(n) double click folds \(p.small)"); p.shut(); say("\(n) left \(Pin.all.count)")
        }
        // 六隻的腳印（視窗本身不變淡，只看顏色）
        Prefs.d.set(true, forKey: "pinCat"); let short = img.cropping(to: CGRect(x: 0, y: 0, width: 500, height: 100))!
        for (i, c) in Note.Cat.allCases.enumerated() { Pin.show(short, scale: 2, on: S, cat: c); let p = Pin.all.last!; p.setFrameOrigin(NSPoint(x: 300 + CGFloat(i % 3) * 280, y: 420 + CGFloat(i / 3) * 110)); p.contentView!.mouseEntered(with: NSEvent()); p.clear(0.2 * CGFloat(i % 5 + 1)); p.alphaValue = 1 }; await nap(0.7); await snap("ui-paws", CGRect(x: 290, y: H - 640, width: 850, height: 230)); Pin.all.last!.shutAll()
        // 六隻收起來的樣子、很小的圖
        Prefs.d.set(true, forKey: "pinCat"); for (i, c) in Note.Cat.allCases.enumerated() { Pin.show(img, scale: 2, on: S, cat: c); let p = Pin.all.last!; p.fold(); await nap(0.35); p.setFrameOrigin(NSPoint(x: 300 + CGFloat(i) * 70, y: 420)) }; await nap(0.7); await snap("ui-heads", CGRect(x: 290, y: H - 500, width: 510, height: 90)); Pin.all.last!.shutAll()
        Pin.show(img.cropping(to: CGRect(x: 40, y: 40, width: 60, height: 40))!, scale: 2, on: S, cat: .black); let t = Pin.all.last!; t.contentView!.mouseEntered(with: NSEvent()); await nap(0.4); await snap("ui-tiny", CGRect(x: t.frame.minX - 14, y: H - t.frame.maxY - 14, width: t.frame.width + 28, height: t.frame.height + 28)); t.shut(); Pin.mouse = { NSEvent.mouseLocation }
    }
    /// 閒置之後第一次截：畫面出來馬上點，多久才看到縮圖（COLD=area／window，WAIT＝出來之後等幾秒才點）
    static func cold() async {
        let e = ProcessInfo.processInfo.environment, area = e["COLD"] == "area", wait = Double(e["WAIT"] ?? "") ?? 0.05
        let st = stage(), c = win.convertToScreen(st.frame), p = CGPoint(x: c.midX, y: c.midY); await nap(0.3)
        for n in 1...2 {
            App.shared.take(area ? .area : .window); guard let v = veil(), let w = v.window else { say("no veil"); return }
            func ev(_ t: NSEvent.EventType, _ d: CGFloat = 0) -> NSEvent { let q = w.convertPoint(fromScreen: p); return NSEvent.mouseEvent(with: t, location: CGPoint(x: q.x + d, y: q.y + d), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
            v.mouseMoved(with: ev(.mouseMoved)); await nap(wait); let t = CACurrentMediaTime(); v.mouseDown(with: ev(.leftMouseDown)); if area { v.mouseDragged(with: ev(.leftMouseDragged, 90)); v.mouseUp(with: ev(.leftMouseUp, 90)) }
            let gone = !w.isVisible; while Shelf.shared.cards.isEmpty, CACurrentMediaTime() - t < 12 { await nap(0.004) }
            say("\(n == 1 ? "first" : "second") \(area ? "area" : "window") clicked \(Int(wait * 1000)) ms after overlay: overlay gone at once \(gone), card after \(Int((CACurrentMediaTime() - t) * 1000)) ms"); Shelf.shared.shutAll(); await nap(0.5)
        }
        win.close()
    }
    /// 從選單列的貓選「視窗」，出來之後過一會點一下、再點一下
    static func cat() async {
        let st = stage(), c = win.convertToScreen(st.frame), p = CGPoint(x: c.midX, y: c.midY); await nap(0.5); var got = 0; let old = Picker.shared.onWindow; Picker.shared.onWindow = { _, _ in got += 1 }
        for wait in [0.02, 0.15, 0.6] {
            NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first?.activate(); NSApp.deactivate(); await nap(0.2)
            var log: [String] = []; let t0 = CACurrentMediaTime(); func at() -> Int { Int((CACurrentMediaTime() - t0) * 1000) }
            let spy = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { log.append("\(at()) \($0.type == .leftMouseDown ? "down" : "up") \($0.window is Veil ? "veil" : "other")"); return $0 }
            var n = 0; let tick = Timer(timeInterval: 0.02, repeats: true) { _ in MainActor.assumeIsolated {
                guard Picker.shared.kind != nil, let v = veil(), let w = v.window, w.isVisible else { return }; n += 1
                func ev(_ t: NSEvent.EventType) -> NSEvent { NSEvent.mouseEvent(with: t, location: w.convertPoint(fromScreen: p), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
                if n == 1 { log.append("\(at()) overlay"); v.mouseMoved(with: ev(.mouseMoved)) }
                let first = 1 + Int(wait / 0.02); for (i, k) in [first, first + 20].enumerated() where n == k { log.append("\(at()) click \(i + 1), taken so far \(got)"); NSApp.postEvent(ev(.leftMouseDown), atStart: false); NSApp.postEvent(ev(.leftMouseUp), atStart: false) }
            } }; RunLoop.main.add(tick, forMode: .common)
            var top = "", menus = 0; let eye = Timer(timeInterval: 0.008, repeats: true) { _ in MainActor.assumeIsolated {
                let q = NSWindow.windowNumber(at: p, belowWindowWithWindowNumber: 0), w = NSApp.windows.first { $0.windowNumber == q }, now = w is Veil ? "veil" : w === win ? "window below" : w.map { "\(type(of: $0))" } ?? "another app"
                if now != top { top = now; log.append("\(at()) system would give a click to: \(now)") }
                let m = NSApp.windows.filter { $0.isVisible && $0.level.rawValue == 101 }.count; if m != menus { menus = m; log.append("\(at()) menu windows \(m), mode \(RunLoop.current.currentMode?.rawValue ?? "-")") }
            } }; RunLoop.main.add(eye, forMode: .common)
            let g = got; App.shared.choose(.window) { log.append("\(at()) \($0)") }; await nap(wait + 0.9); tick.invalidate(); eye.invalidate(); if let spy { NSEvent.removeMonitor(spy) }
            say("after \(Int(wait * 1000)) ms: taken \(got > g)\n   " + log.joined(separator: "\n   ")); if Picker.shared.kind != nil { Picker.shared.cancel() }; await nap(0.3)
        }
        Picker.shared.onWindow = old; win.close()
    }
    /// 選取畫面一出來就點：系統把那一點算給哪個視窗，還有我們收到點擊之後有沒有真的截
    static func click() async {
        let st = stage(), c = win.convertToScreen(st.frame), p = CGPoint(x: c.midX, y: c.midY); await nap(0.5)
        var got = 0; let old = Picker.shared.onWindow; Picker.shared.onWindow = { _, _ in got += 1 }
        for (name, act) in [("window", Act.window), ("area", .area), ("window again", .window), ("area again", .area)] {
            App.shared.take(act); let t = CACurrentMediaTime(); var last = -1, log: [String] = []
            let mine = NSApp.windows.filter { $0 is Veil }.map(\.windowNumber)
            while CACurrentMediaTime() - t < 0.7 { let n = NSWindow.windowNumber(at: p, belowWindowWithWindowNumber: 0); if n != last { last = n; log.append("\(Int((CACurrentMediaTime() - t) * 1000))ms \(mine.contains(n) ? "ours" : n == win.windowNumber ? "window below" : "other \(n)")") }; await nap(0.002) }
            say("hit \(name): " + log.joined(separator: " → ") + " key \(NSApp.windows.contains { $0 is Veil && $0.isKeyWindow }) active \(NSApp.isActive)"); Picker.shared.cancel(); await nap(0.4)
        }
        // 平常用的時候 Nyanshot 在背景，最前面是別的 App；事件繞一圈系統再回來，和真的點比較像
        var seen: [String] = []; let spy = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown]) { seen.append("\($0.type.rawValue)@\($0.window is Veil ? "veil" : $0.window == nil ? "none" : "other")"); return $0 }
        for back in [false, true] { for real in [false] { for wait in [0.0, 0.03, 0.1, 0.3, 0.8] {
            if back { NSApp.deactivate(); NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first?.activate(); await nap(0.25) } else { NSApp.activate(); await nap(0.1) }
            let was = NSApp.isActive; App.shared.take(.window); guard let v = veil(), let w = v.window else { say("no veil"); return }
            func ev(_ t: NSEvent.EventType) -> NSEvent { NSEvent.mouseEvent(with: t, location: w.convertPoint(fromScreen: p), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
            v.mouseMoved(with: ev(.mouseMoved)); await nap(wait); let n = got; seen = []; let key = w.isKeyWindow
            NSApp.postEvent(ev(.leftMouseDown), atStart: false); NSApp.postEvent(ev(.leftMouseUp), atStart: false)
            await nap(0.15); say("\(back ? "back " : "front") \(real ? "system" : "inside") active \(was)→\(NSApp.isActive) key \(key) after \(Int(wait * 1000)) ms → \(got > n ? "taken" : Picker.shared.kind == nil ? "CLOSED" : "IGNORED") \(seen)"); if Picker.shared.kind != nil { Picker.shared.cancel() }; await nap(0.1)
        } } }
        if let spy { NSEvent.removeMonitor(spy) }
        Picker.shared.onWindow = old; win.close()
    }
    /// 各種比例的卡片
    static func ratio() async {
        let doc = lines(400); doc.appearance = NSAppearance(named: .aqua); let b = doc.bitmapImageRepForCachingDisplay(in: doc.bounds)!; doc.cacheDisplay(in: doc.bounds, to: b); let all = b.cgImage!, W = all.width
        for (n, r) in [("flat", 0.1), ("wide", 0.3), ("usual", 0.62), ("tall", 1.5), ("long", 3.2), ("huge", 14)] as [(String, Double)] {
            let i = all.cropping(to: CGRect(x: 0, y: 0, width: W, height: min(all.height, Int(Double(W) * r))))!; let t = Item(image: i, scale: 2); Shelf.shared.add(t); await nap(0.9); let c = Shelf.shared.cards.last!
            say("\(n) \(i.width)x\(i.height) card \(Int(c.frame.height)) picture \(Int(c.frame.height - Note.edge - Note.strip - Note.ear)) want \(Int(210 * Double(i.height) / Double(i.width)))")
            let q = CGRect(x: 0, y: NSScreen.main!.frame.height - c.frame.maxY - 16, width: 252, height: c.frame.height + 32); await snap("ratio-\(n)", q); (c.contentView as! CardView).mouseEntered(with: NSEvent()); await nap(0.3); await snap("ratio-\(n)-on", q); Shelf.shared.shutAll(); await nap(0.35)
        }
        let film = Item(file: out.appending(path: "none.mp4"), kind: .video); film.thumb = Pic.thumb(all.cropping(to: CGRect(x: 0, y: 0, width: W, height: W * 3 / 10))!); Shelf.shared.add(film); await nap(0.9)
        if let c = Shelf.shared.cards.last { (c.contentView as! CardView).mouseEntered(with: NSEvent()); await nap(0.3); await snap("ratio-film-on", CGRect(x: 0, y: NSScreen.main!.frame.height - c.frame.maxY - 16, width: 252, height: c.frame.height + 32)); say("film card \(Int(c.frame.height))") }
        Shelf.shared.shutAll(); await nap(0.35)
        let two = all.cropping(to: CGRect(x: 0, y: 0, width: W, height: min(all.height, W * 5)))!; for _ in 0..<2 { Shelf.shared.add(Item(image: two, scale: 2)); await nap(0.5) }
        let v = NSScreen.main!.visibleFrame; say("two long cards \(Shelf.shared.cards.count) (want 2) inside \(Shelf.shared.cards.allSatisfy { v.contains($0.frame) })"); await snap("ratio-two", CGRect(x: 0, y: 0, width: 252, height: NSScreen.main!.frame.height)); Shelf.shared.shutAll(); await nap(0.35)
    }
    /// 設定裡的選項真的有作用
    static func options() async {
        let d = Prefs.d, keys = ["right", "auto", "pin", "edit", "card", "card.rec"], old = keys.map { d.object(forKey: $0) }
        defer { for (k, v) in zip(keys, old) { d.set(v, forKey: k) } }
        let i = try! await Shooter.shared.area(CGRect(x: 100, y: 100, width: 300, height: 200), NSScreen.main!), v = NSScreen.main!.visibleFrame
        d.set(true, forKey: "right"); d.set(2, forKey: "auto"); App.shared.deliver(Item(image: i, scale: 2)); await nap(0.7)
        say("right edge gap \(v.maxX - (Shelf.shared.cards.first?.frame.maxX ?? 0)) (want 16)"); await nap(0.7); say("still there at 1.4 s \(Shelf.shared.cards.count)"); await nap(1.5); say("auto shut \(Shelf.shared.cards.isEmpty) closed \(Shelf.shared.closed.count)")
        App.shared.take(.reopen); await nap(0.4); say("reopen \(Shelf.shared.cards.count)"); Shelf.shared.shutAll(); d.set(0, forKey: "auto"); d.set(false, forKey: "right")
        d.set(true, forKey: "pin"); d.set(true, forKey: "edit"); App.shared.deliver(Item(image: i, scale: 2)); await nap(0.6)
        let pins = NSApp.windows.compactMap { $0 as? Pin }.filter(\.isVisible); say("pin \(pins.count) \(pins.first?.frame.size ?? .zero) editor \(Editor.open.count) cards \(Shelf.shared.cards.count)"); pins.forEach { $0.shut() }; Editor.open.first?.window.close(); await nap(0.5); say("editor closed → cards \(Shelf.shared.cards.count)"); Shelf.shared.shutAll()
        d.set(false, forKey: "pin"); d.set(false, forKey: "edit"); d.set(false, forKey: "card"); App.shared.deliver(Item(image: i, scale: 2)); await nap(0.3); say("card off → \(Shelf.shared.cards.count)")
        App.shared.perform(Selector(("openPaste"))); await nap(0.6); say("open clipboard editor \(Editor.open.count) \(Editor.open.first?.window.frame.size ?? .zero)"); Editor.open.first?.window.close(); await nap(0.3); Shelf.shared.shutAll()
    }
    static func misc() async {
        say("folder \(Prefs.folderName)")
let back = NSWindow(contentRect: NSScreen.main!.frame, styleMask: .borderless, backing: .buffered, defer: false); back.isReleasedWhenClosed = false; back.contentView = NSHostingView(rootView: LinearGradient(colors: [.blue, .teal, .yellow, .pink, .purple], startPoint: .topLeading, endPoint: .bottomTrailing).overlay(Text("貓貓貓貓貓貓").font(.system(size: 190, weight: .black)).foregroundStyle(.white.opacity(0.5)))); back.orderFrontRegardless(); defer { back.close() }
        for t in SettingsWindow.Tab.allCases { SettingsWindow.show(t); await nap(0.75); if let w = NSApp.windows.first(where: { $0.title == T("set.title") }) { say("tab \(t.rawValue) \(Int(w.frame.width))x\(Int(w.frame.height))"); await snap("set-\(t)", CGRect(x: w.frame.minX - 30, y: NSScreen.main!.frame.height - w.frame.maxY - 30, width: w.frame.width + 60, height: w.frame.height + 60)) } }
        NSApp.windows.first { $0.title == T("set.title") }?.close(); back.close(); await nap(0.2)
        _ = stage(); await nap(0.2); Timing.shared.run(2, over: CGRect(x: 760, y: 300, width: 400, height: 300), on: NSScreen.main!) { say("timer fired") }; await nap(0.5); await snap("timer", CGRect(x: 660, y: 200, width: 640, height: 520)); while Timing.shared.left > 0 { await nap(0.02) }; await nap(0.05); await snap("timer-wink", CGRect(x: 660, y: 200, width: 640, height: 520)); await nap(0.5)
        for (n, m, c) in [("usual", CatIcon.Mood.usual, false), ("colour", .usual, true), ("rec", .recording, false)] { let i = CatIcon.menu(m, colour: c); let b = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 144, pixelsHigh: 144, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!; b.size = i.size; NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: b); NSColor(white: 0.93, alpha: 1).setFill(); NSRect(origin: .zero, size: i.size).fill(); i.draw(in: NSRect(origin: .zero, size: i.size)); NSGraphicsContext.restoreGraphicsState(); Pic.write(b.cgImage!, scale: 2, to: out.appending(path: "menu-\(n).png")) }
        win.close()
    }

    static func more() async {
        // 不搶前景、游標、鍵盤
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier; App.shared.take(.area); await nap(0.35); let v = veil()!
        say("front app unchanged \(front == NSWorkspace.shared.frontmostApplication?.bundleIdentifier) overlay key \(v.window!.isKeyWindow) crosshair \(NSCursor.currentSystem?.image.tiffRepresentation == NSCursor.crosshair.image.tiffRepresentation) size \(NSCursor.currentSystem?.image.size ?? .zero) want \(NSCursor.crosshair.image.size)")
        if let t = NSCursor.currentSystem?.image.tiffRepresentation { try? NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:])?.write(to: out.appending(path: "cursor.png")) }
        let esc = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: v.window!.windowNumber, context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53)!
        NSApp.sendEvent(esc); await nap(0.1); say("esc closes \(Picker.shared.kind == nil && !v.window!.isVisible)")
        // 定住畫面再截、存到桌面
        _ = stage(); await nap(0.3); Prefs.d.set(true, forKey: "freeze"); App.shared.take(.area); await nap(0.8); await drag(v, CGPoint(x: 720, y: 330), CGPoint(x: 900, y: 430)); await nap(0.4); Prefs.d.set(false, forKey: "freeze")
        if let i = Shelf.shared.cards.last?.item { Pic.write(i.image!, scale: 2, to: out.appending(path: "freeze.png")); say("freeze \(i.image!.width)x\(i.image!.height)"); let u = i.save(); say("saved \(u?.path ?? "nil") exists \(u.map { FileManager.default.fileExists(atPath: $0.path) } ?? false)"); if let u { try? FileManager.default.removeItem(at: u) } } else { say("freeze: no card") }
        Shelf.shared.shutAll()
        // 系統聲音＋混音
        do {
            let c = try await Shooter.look(), u = Item.fresh("t", "mp4"), t = try Tape(.init(filter: try Shooter.filter(c, NSScreen.main!, hideIcons: false), rect: CGRect(x: 700, y: 300, width: 401, height: 301), scale: 2, fps: 60, mic: false, audio: true, cursor: true, clicks: true), to: u)
            try await t.start(); await nap(2); let n = try await t.finish(), a = AVURLAsset(url: u), s = try await a.loadTracks(withMediaType: .audio), vt = try await a.loadTracks(withMediaType: .video)[0]
            say("audio recording \(String(format: "%.2f", n)) s, audio tracks \(s.count), video \(try await vt.load(.naturalSize))")
            let m = AVMutableComposition(), len = try await a.load(.duration); for (tr, k) in [(vt, AVMediaType.video), (s[0], .audio), (s[0], .audio)] { try m.addMutableTrack(withMediaType: k, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(CMTimeRange(start: .zero, duration: len), of: tr, at: .zero) }
            let two = Item.fresh("two", "mp4"), e = AVAssetExportSession(asset: m, presetName: AVAssetExportPresetPassthrough)!; try await e.export(to: two, as: .mp4); let before = try await AVURLAsset(url: two).loadTracks(withMediaType: .audio).count
            try await Movie.merge(two); let b = AVURLAsset(url: two); say("merge audio tracks \(before)→\(try await b.loadTracks(withMediaType: .audio).count) length \(String(format: "%.2f", try await b.load(.duration).seconds)) playable \(try await b.load(.isPlayable))")
        } catch { say("audio failed \(error)") }
        win.close()
    }
}
