import AppKit
import ImageIO
import SwiftUI

@main struct Main {
    static func main() {
        let a = NSApplication.shared; a.delegate = App.shared; a.setActivationPolicy(.accessory); a.run()
    }
}

@MainActor final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static let shared = App()
    private var item: NSStatusItem!
    private let menu = NSMenu()

    func applicationDidFinishLaunching(_ n: Notification) {
        Prefs.setup(); Item.tidy(); Hotkeys.shared.fire = { [weak self] in self?.take($0) }; Hotkeys.shared.reload()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength); item.autosaveName = "Nyanshot"
        item.button?.target = self; item.button?.action = #selector(tapped); item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp]); item.button?.imagePosition = .imageLeading
        item.button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium); menu.delegate = self; menu.autoenablesItems = false; face()
        Recorder.shared.changed = { [weak self] in self?.face() }
        Picker.shared.onArea = { [weak self] in self?.area($0, $1, $2, $3) }; Picker.shared.onWindow = { [weak self] in self?.window($0, $1) }
        Picker.shared.prepare()
        // 系統會自己在「編輯」選單加上聽寫和表情符號，還會去讀聽寫的設定；這裡用不到，不讓它加
        Prefs.d.register(defaults: ["NSDisabledDictationMenuItem": true, "NSDisabledCharacterPaletteMenuItem": true])
        NSApp.mainMenu = Self.bar()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { if Picker.shared.kind == nil { Picker.shared.prepare() }; Shelf.shared.arrange() } }
        #if SELFTEST
        SelfTest.go(); alone(); return
        #else
        if !CGPreflightScreenCaptureAccess() { Welcome.show() }; alone()
        #endif
    }
    /// 在系統設定打開權限時，macOS 會說要「結束並重新打開」，但有時只結束、沒有再打開。授權視窗還在的時候被系統結束，就自己開回來；登出、關機不算
    private var leaving = false
    func applicationShouldTerminate(_ a: NSApplication) -> NSApplication.TerminateReply {
        guard !leaving, Welcome.showing, let e = NSAppleEventManager.shared().currentAppleEvent, e.eventID == kAEQuitApplication, e.attributeDescriptor(forKeyword: AEKeyword(kAEQuitReason)) == nil else { return .terminateNow }
        leaving = true; Welcome.again { NSApp.reply(toApplicationShouldTerminate: true) }; return .terminateLater
    }
    /// 系統也開了一個的話，只留先開的那個
    private func alone() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            let me = NSRunningApplication.current
            if NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier!).contains(where: { $0 != me && !$0.isTerminated && ($0.launchDate ?? .distantFuture, $0.processIdentifier) < (me.launchDate ?? .distantFuture, me.processIdentifier) }) { self.leaving = true; NSApp.terminate(nil) }
        }
    }
    func applicationSupportsSecureRestorableState(_ a: NSApplication) -> Bool { true }
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows v: Bool) -> Bool { if !v { SettingsWindow.show() }; return true }
    var busyWindows: Bool { !Editor.open.isEmpty || !Trimmer.open.isEmpty || SettingsWindow.showing }

    // MARK: 選單列

    func face() {
        let r = Recorder.shared; item.button?.image = CatIcon.menu(r.running ? (r.paused ? .paused : .recording) : .usual, colour: Prefs.on("color")); item.button?.title = r.running ? " " + r.clock : ""
        if !popped { item.menu = r.running ? nil : menu }
    }
    /// 只有錄影時會走到這裡：點貓就是停，按右鍵才開選單。平常選單交給系統；要等放開才動作，不然放開的那一下會被選單收走，之後就一直卡在等放開
    private var popped = false
    @objc private func tapped() {
        if NSApp.currentEvent?.type != .rightMouseUp { Recorder.shared.stop(); return }
        popped = true; item.menu = menu; item.button?.performClick(nil); popped = false; face()
    }
    func menuNeedsUpdate(_ m: NSMenu) {
        guard m === menu else { return }; m.removeAllItems()
        func add(_ s: String, _ icon: Icons.Name?, _ f: Selector, _ tag: Int = 0, key: Key? = nil, on: Bool = true) {
            let i = m.addItem(withTitle: s, action: f, keyEquivalent: key?.letter ?? ""); i.keyEquivalentModifierMask = key?.flags ?? []; i.target = self; i.tag = tag; i.isEnabled = on
            if let icon { i.image = Icons.menu(icon)
                if i.responds(to: Selector(("setPreferredImageVisibility:"))) { i.setValue(1, forKey: "preferredImageVisibility") } }   // macOS 27 起選單圖示預設藏起來，要指定才顯示
        }
        func line() { m.addItem(.separator()) }
        m.minimumWidth = 250
        for (n, a) in Act.allCases.enumerated() where a != .reopen && a != .clip { add(a.name, a.icon, #selector(pick), n, key: Prefs.key(a), on: a != .last || Prefs.d.object(forKey: "lastScreen") != nil) }
        line(); let h = Prefs.on("hideIcons"); add(T(h ? "menu.iconsShow" : "menu.iconsHide"), h ? .show : .hide, #selector(icons))
        line(); add(T("menu.open"), .open, #selector(openFile)); add(T("menu.openClip"), .paste, #selector(openPaste), on: NSPasteboard.general.availableType(from: [.png, .tiff]) != nil); add(Act.clip.name, .note, #selector(pick), Act.allCases.firstIndex(of: .clip)!, key: Prefs.key(.clip)); add(T("menu.pinFile"), .pin, #selector(pinFile))
        line(); add(Act.reopen.name, .reopen, #selector(pick), Act.allCases.firstIndex(of: .reopen)!, key: Prefs.key(.reopen), on: !Shelf.shared.closed.isEmpty)
        line(); add(T("menu.about"), nil, #selector(about))
        line(); add(T("menu.settings"), nil, #selector(settings), key: Key(code: 43, mods: 256))
        line(); add(T("menu.quit"), nil, #selector(quit))
    }
    @objc private func icons() { Prefs.d.set(!Prefs.on("hideIcons"), forKey: "hideIcons") }
    @objc private func about() { SettingsWindow.show(.about) }
    /// 選一張圖
    private func choose(_ s: String) -> Item? {
        let p = NSOpenPanel(); p.allowedContentTypes = [.image]; p.prompt = s; NSApp.activate()
        guard p.runModal() == .OK, let u = p.url, let i = Pic.read(u) else { return nil }
        let dpi = CGImageSourceCreateWithURL(u as CFURL, nil).flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) as? [CFString: Any] }?[kCGImagePropertyDPIWidth] as? Double ?? 72
        return Item(image: i, scale: dpi >= 143 ? 2 : 1)
    }
    @objc private func openFile() { if let t = choose(T("open")) { Editor.open(t) } }
    @objc private func pinFile() { if let t = choose(T("pinIt")), let i = t.image { Pin.show(i, scale: t.scale, on: .underMouse, cat: t.cat) } }
    @objc private func openPaste() {
        guard let i = NSImage(pasteboard: .general), let c = i.cgImage(forProposedRect: nil, context: nil, hints: nil) else { sorry(T("err.noImage"), T("err.noImageSay")); return }
        Editor.open(Item(image: c, scale: max(1, (CGFloat(c.width) / max(1, i.size.width)).rounded())))
    }
    @objc private func pick(_ i: NSMenuItem) { 
        let a = Act.allCases[i.tag]   // 走到這裡選單已經淡出了；直接拍整個畫面的再多等一下，免得拍到殘影
        if a == .screen || a == .last || Prefs.on("freeze") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { self.take(a) } } else { DispatchQueue.main.async { self.take(a) } }
    }
    @objc private func settings() { SettingsWindow.show() }
    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: 截

    func allowed() -> Bool { if CGPreflightScreenCaptureAccess() { return true }; Welcome.show(); return false }

    func take(_ a: Act) {
        if a == .reopen { Shelf.shared.reopen(); return }
        if a == .clip { if !Pin.paste() { sorry(T("err.noClip"), T("err.noClipSay")) }; return }
        if Recorder.shared.running { if a == .record { Recorder.shared.stop(); return } }
        if Timing.shared.running { Timing.shared.stop(); Picker.shared.release(); return }
        if Scroller.shared.running { if a == .scroll { Scroller.shared.done() }; return }
        if Recorder.shared.running, a == .all || a == .scroll || a == .timer { return }   // 錄影時框還在用
        switch a {
        case .area: Picker.shared.begin(.area); case .all: Picker.shared.begin(.all); case .window: Picker.shared.begin(.window)
        case .scroll: Picker.shared.begin(.scroll); case .timer: Picker.shared.begin(.timer); case .record: Picker.shared.begin(.record)
        case .screen: guard allowed() else { return }; let s = NSScreen.underMouse; shoot(CGRect(origin: .zero, size: s.frame.size), s)
        case .last: guard allowed() else { return }; let n = Prefs.d.integer(forKey: "lastScreen"), s = NSScreen.screens.first { Int($0.id) == n } ?? .underMouse; if let r = Prefs.lastRect(s) { shoot(r, s) }
        case .reopen, .clip: break
        }
    }
    private func area(_ k: Picker.Kind, _ r: CGRect, _ s: NSScreen, _ ice: CGImage?) {
        switch k {
        case .scroll: Scroller.shared.begin(r, s)
        case .record: Recorder.shared.begin(r, s)
        case .timer: Timing.shared.run(max(1, Prefs.d.object(forKey: "wait") as? Int ?? 5), over: r, on: s) { Picker.shared.release(); self.shoot(r, s) }
        default: if let ice { Shooter.click(); give(ice, s.backingScaleFactor, s) } else { shoot(r, s) }
        }
    }
    private func shoot(_ r: CGRect, _ s: NSScreen) {
        Task { do { let i = try await Shooter.shared.area(r, s); Shooter.click(); give(i, s.backingScaleFactor, s) } catch { sorry(T("err.shot"), error.localizedDescription) } }
    }
    private func window(_ id: CGWindowID, _ s: NSScreen) {
        Task { do { let (i, k) = try await Shooter.shared.window(id); Shooter.click(); give(i, k, s) } catch { sorry(T("err.shot"), error.localizedDescription) } }
    }
    private func give(_ i: CGImage, _ k: CGFloat, _ s: NSScreen) { let t = Item(image: i, scale: k); t.home = s; deliver(t) }
    /// 截完之後做什麼，照設定
    func deliver(_ t: Item) {
        let rec = t.kind != .image, k = rec ? ".rec" : ""
        if Prefs.on("copy" + k) { t.copy() }; if Prefs.on("save" + k) { t.save() }
        if !rec, Prefs.on("pin"), let i = t.image { Pin.show(i, scale: t.scale, on: t.home, cat: t.cat) }
        if !rec, Prefs.on("edit") { Editor.open(t) } else if t.kind == .video, Prefs.on("trim") { Trimmer.open(t) } else if Prefs.on("card" + k) { Shelf.shared.add(t) }
    }
    /// 設定裡換了語言：開著的都跟著換
    func speak() { Words.refresh(); NSApp.mainMenu = Self.bar(); SettingsWindow.speak(); Editor.open.forEach { $0.speak() }; Shelf.shared.cards.forEach { $0.speak() } }
    func sorry(_ a: String, _ b: String) { let x = NSAlert(); x.messageText = a; x.informativeText = b; NSApp.activate(); x.runModal() }

    #if SELFTEST
    var cat: NSStatusBarButton { item.button! }
    var menuForTest: NSMenu { menu }
    /// 像真的一樣按下選單列的貓、用鍵盤選到那一項（會閃一下再淡出）；回傳時間
    func choose(_ a: Act, log: @escaping (String) -> Void) {
        let e = NSEvent.mouseEvent(with: .leftMouseDown, location: cat.convert(NSPoint(x: cat.bounds.midX, y: cat.bounds.midY), to: nil), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: cat.window!.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        func key(_ c: UInt16, _ s: String) { for t in [NSEvent.EventType.keyDown, .keyUp] { NSApp.postEvent(NSEvent.keyEvent(with: t, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil, characters: s, charactersIgnoringModifiers: s, isARepeat: false, keyCode: c)!, atStart: false) } }
        let n = Act.allCases.firstIndex(of: a)!
        let k = Timer(timeInterval: 0.5, repeats: false) { _ in MainActor.assumeIsolated { for _ in 0...n { key(125, "\u{F701}") } } }; RunLoop.main.add(k, forMode: .common)
        let r = Timer(timeInterval: 0.9, repeats: false) { _ in MainActor.assumeIsolated { log("return pressed on \(self.menu.highlightedItem?.title ?? "nothing")"); key(36, "\r") } }; RunLoop.main.add(r, forMode: .common)
        let g = Timer(timeInterval: 3, repeats: false) { [menu] _ in MainActor.assumeIsolated { menu.cancelTracking() } }; RunLoop.main.add(g, forMode: .common)
        cat.window!.sendEvent(e); g.invalidate(); log("cat button let go")
    }
    func popMenu(_ p: NSPoint) { let t = Timer(timeInterval: 2.5, repeats: false) { [menu] _ in MainActor.assumeIsolated { menu.cancelTracking() } }; RunLoop.main.add(t, forMode: .common); menu.popUp(positioning: nil, at: p, in: nil) }
    #endif
    private static func bar() -> NSMenu {
        let b = NSMenu()
        func sub(_ t: String, _ l: [(String, Selector, String, NSEvent.ModifierFlags)?]) {
            let i = b.addItem(withTitle: t, action: nil, keyEquivalent: ""), m = NSMenu(title: t); i.submenu = m
            for x in l { if let x { m.addItem(withTitle: x.0, action: x.1, keyEquivalent: x.2).keyEquivalentModifierMask = x.3 } else { m.addItem(.separator()) } }
        }
        let c = NSEvent.ModifierFlags.command
        sub("Nyanshot", [(T("menu.settings"), #selector(settings), ",", c), nil, (T("bar.quit"), #selector(NSApplication.terminate), "q", c)])
        sub(T("bar.file"), [(T("save"), #selector(Editor.saveDocument), "s", c), (T("saveAs"), #selector(Editor.saveDocumentAs), "s", [.command, .shift]), nil, (T("close"), #selector(NSWindow.performClose), "w", c)])
        sub(T("bar.edit"), [(T("undo"), #selector(Canvas.undo(_:)), "z", c), (T("redo"), #selector(Canvas.redo(_:)), "z", [.command, .shift]), nil, (T("bar.cut"), #selector(NSText.cut), "x", c), (T("copy"), #selector(Canvas.copy(_:)), "c", c), (T("bar.copyAll"), #selector(Editor.copyAll), "c", [.command, .shift]), (T("bar.duplicate"), #selector(Canvas.duplicate(_:)), "d", c), (T("bar.paste"), #selector(NSText.paste), "v", c), (T("bar.selectAll"), #selector(NSText.selectAll), "a", c)])
        sub(T("bar.view"), [(T("zoomIn"), #selector(Editor.bigger), "+", c), (T("zoomOut"), #selector(Editor.smaller), "-", c), (T("actual"), #selector(Editor.actual), "1", c), (T("fit"), #selector(Editor.whole), "0", c)])
        return b
    }
}
