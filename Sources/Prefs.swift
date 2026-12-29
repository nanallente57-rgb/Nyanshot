import AppKit
import Carbon.HIToolbox

/// 每一種截法。rawValue 會存進設定，別改。
enum Act: String, CaseIterable, Identifiable {
    case all, area, last, screen, window, scroll, timer, record, reopen, clip   // 順序就是選單的順序（照 CleanShot）
    var id: String { rawValue }
    var name: String { T("act.\(rawValue)") }
    var icon: Icons.Name {
        switch self { case .all: .all; case .area: .area; case .last: .last; case .screen: .screen; case .window: .window; case .scroll: .scroll; case .timer: .timer; case .record: .record; case .reopen: .reopen; case .clip: .note }
    }
}

struct Key: Codable, Equatable {
    var code: UInt32, mods: UInt32   // Carbon 的鍵碼和修飾鍵
    static let area = Key(code: UInt32(kVK_ANSI_A), mods: UInt32(controlKey | cmdKey))
    static let clip = Key(code: UInt32(kVK_ANSI_P), mods: UInt32(controlKey | cmdKey))
    static let all = Key(code: UInt32(kVK_ANSI_Z), mods: UInt32(controlKey | cmdKey))
}

enum Prefs {
    static let d = UserDefaults.standard
    static func setup() {
        d.register(defaults: ["sound": true, "card": true, "copy": false, "save": false, "edit": false, "pin": false, "card.rec": true, "copy.rec": false, "save.rec": false, "trim": false, "right": false, "dragShut": true, "auto": 0, "cats": true, "pinCat": true, "wait": 5, "hideIcons": true, "shadow": true,
                              "freeze": false, "cursor": false, "jpeg": false, "color": false,
                              "fps": 60, "half": false, "mic": false, "audio": false, "recCursor": true, "clicks": true, "gifWidth": 960,
                              "markColor": 0, "markSize": 2])
        if d.data(forKey: "key.area") == nil, !d.bool(forKey: "keysSet") { set(.area, .area); set(.all, .all); d.set(true, forKey: "keysSet") }
        if !d.bool(forKey: "clipKeySet") { if key(.clip) == nil { set(.clip, .clip) }; d.set(true, forKey: "clipKeySet") }
    }
    static func on(_ k: String) -> Bool { d.bool(forKey: k) }

    static func key(_ a: Act) -> Key? { d.data(forKey: "key.\(a.rawValue)").flatMap { try? JSONDecoder().decode(Key.self, from: $0) } }
    static func set(_ a: Act, _ k: Key?) { d.set(k.flatMap { try? JSONEncoder().encode($0) }, forKey: "key.\(a.rawValue)") }

    // MARK: 存檔的位置

    /// 沙盒裡的「家」是容器，這裡要真的家目錄
    static let home = URL(fileURLWithPath: String(cString: getpwuid(getuid()).pointee.pw_dir))
    private static var opened: URL?
    /// 給人看的資料夾名稱（Desktop → 桌面）
    static var folderName: String { let u = folder; if opened == nil { return T("desktop") }; return (try? u.resourceValues(forKeys: [.localizedNameKey]).localizedName) ?? FileManager.default.displayName(atPath: u.path) }
    static var folder: URL {
        if let u = opened { return u }
        var stale = false
        if let b = d.data(forKey: "folder"), let u = try? URL(resolvingBookmarkData: b, options: .withSecurityScope, bookmarkDataIsStale: &stale), u.startAccessingSecurityScopedResource() {
            opened = u; return u
        }
        return home.appending(path: "Desktop")
    }
    /// nil＝回到桌面
    static func setFolder(_ u: URL?) {
        opened?.stopAccessingSecurityScopedResource(); opened = nil; guard let u else { d.removeObject(forKey: "folder"); return }
        d.set(try? u.bookmarkData(options: .withSecurityScope), forKey: "folder")
    }

    // MARK: 上次框的區域（螢幕左上角起算）

    static func lastRect(_ screen: NSScreen) -> CGRect? {
        guard let a = d.array(forKey: "last.\(screen.id)") as? [Double], a.count == 4 else { return nil }
        let r = CGRect(x: a[0], y: a[1], width: a[2], height: a[3]).intersection(CGRect(origin: .zero, size: screen.frame.size))
        return r.width > 8 && r.height > 8 ? r : nil
    }
    static func remember(_ r: CGRect, _ screen: NSScreen) {
        d.set([r.minX, r.minY, r.width, r.height].map(Double.init), forKey: "last.\(screen.id)"); d.set(Int(screen.id), forKey: "lastScreen")
    }
}

extension NSScreen {
    var id: CGDirectDisplayID { (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? CGMainDisplayID() }
    static var underMouse: NSScreen { screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? main ?? screens[0] }
    /// 螢幕左上角起算的框 → 全域座標（左下角起算），給視窗用
    func global(_ r: CGRect) -> CGRect { CGRect(x: frame.minX + r.minX, y: frame.maxY - r.maxY, width: r.width, height: r.height) }
    func local(_ r: CGRect) -> CGRect { CGRect(x: r.minX - frame.minX, y: frame.maxY - r.maxY, width: r.width, height: r.height) }
}

// MARK: - 全域快速鍵

@MainActor final class Hotkeys {
    static let shared = Hotkeys()
    var fire: (Act) -> Void = { _ in }
    private var refs: [EventHotKeyRef] = []
    private var ready = false

    func reload() {
        if !ready {
            ready = true
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, e, _ in
                var id = EventHotKeyID()
                GetEventParameter(e, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
                let n = Int(id.id)
                MainActor.assumeIsolated { if n == 99 { Hotkeys.shared.escape() } else if Act.allCases.indices.contains(n) { Hotkeys.shared.fire(Act.allCases[n]) } }
                return noErr
            }, 1, &spec, nil, nil)
        }
        pause()
        for (i, a) in Act.allCases.enumerated() {
            guard let k = Prefs.key(a) else { continue }
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: 0x4E59414E, id: UInt32(i))
            // 獨佔：別的截圖 App 登記了同一組鍵也不會一起跳出來；拿不到獨佔才照一般的登記
            if RegisterEventHotKey(k.code, k.mods, id, GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &ref) != noErr { ref = nil; RegisterEventHotKey(k.code, k.mods, id, GetApplicationEventTarget(), 0, &ref) }
            if let ref { refs.append(ref) }
        }
    }
    /// 自動捲的時候鍵盤在別的 App 手上，esc 要登記了才收得到；捲完就還回去
    private var escRef: EventHotKeyRef?, escape: () -> Void = {}
    func esc(_ f: (() -> Void)?) {
        if let escRef { UnregisterEventHotKey(escRef); self.escRef = nil }
        if let f { escape = f; RegisterEventHotKey(UInt32(kVK_Escape), 0, EventHotKeyID(signature: 0x4E59414E, id: 99), GetApplicationEventTarget(), 0, &escRef) }
    }
    /// 正在錄新的快速鍵時先停掉
    func pause() { refs.forEach { UnregisterEventHotKey($0) }; refs = [] }
}

extension Key {
    init?(_ e: NSEvent) {
        var m = 0; let f = e.modifierFlags
        if f.contains(.command) { m |= cmdKey }; if f.contains(.option) { m |= optionKey }; if f.contains(.control) { m |= controlKey }; if f.contains(.shift) { m |= shiftKey }
        let fn = (kVK_F1...kVK_F20).contains(Int(e.keyCode)) || [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12].contains(Int(e.keyCode))
        guard fn || m & (cmdKey | optionKey | controlKey) != 0 else { return nil }
        self.init(code: UInt32(e.keyCode), mods: UInt32(m))
    }
    var flags: NSEvent.ModifierFlags {
        var f: NSEvent.ModifierFlags = []; let m = Int(mods)
        if m & cmdKey != 0 { f.insert(.command) }; if m & optionKey != 0 { f.insert(.option) }; if m & controlKey != 0 { f.insert(.control) }; if m & shiftKey != 0 { f.insert(.shift) }
        return f
    }
    /// 選單右邊顯示用的字（小寫字母才不會多出 ⇧）
    var letter: String {
        let special: [Int: String] = [kVK_Space: " ", kVK_Return: "\r", kVK_Tab: "\t", kVK_Delete: "\u{8}", kVK_Escape: "\u{1b}",
                                      kVK_LeftArrow: "\u{F702}", kVK_RightArrow: "\u{F703}", kVK_UpArrow: "\u{F700}", kVK_DownArrow: "\u{F701}"]
        if let s = special[Int(code)] { return s }
        let f = [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12]
        if let i = f.firstIndex(of: Int(code)) { return String(UnicodeScalar(0xF704 + i)!) }
        guard let src = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(), let p = TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData) else { return "?" }
        let data = Unmanaged<CFData>.fromOpaque(p).takeUnretainedValue() as Data
        var dead: UInt32 = 0, n = 0, out = [UniChar](repeating: 0, count: 4)
        data.withUnsafeBytes { _ = UCKeyTranslate($0.bindMemory(to: UCKeyboardLayout.self).baseAddress!, UInt16(code), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, 4, &n, &out) }
        return String(utf16CodeUnits: out, count: n).lowercased()
    }
    var label: String {
        let m = Int(mods); var s = ""
        if m & controlKey != 0 { s += "⌃" }; if m & optionKey != 0 { s += "⌥" }; if m & shiftKey != 0 { s += "⇧" }; if m & cmdKey != 0 { s += "⌘" }
        let names: [Int: String] = [kVK_Space: T("key.space"), kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_Escape: "esc", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓"]
        let f = [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12]
        return s + (names[Int(code)] ?? f.firstIndex(of: Int(code)).map { "F\($0 + 1)" } ?? letter.uppercased())
    }
}
