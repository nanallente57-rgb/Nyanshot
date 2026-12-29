import AppKit
import ServiceManagement
import SwiftUI

/// 排法照 CleanShot：上面一排圖示分頁，下面標籤靠右、選項靠左；底是毛玻璃，選到的分頁是一塊玻璃
@MainActor enum SettingsWindow {
    static let wide: CGFloat = 620
    private static var w: NSWindow?
    private static let at = Where()
    static var showing: Bool { w?.isVisible ?? false }
    static func show(_ t: Tab? = nil) {
        if let t { at.tab = t }
        if w == nil {
            let n = NSWindow(contentRect: CGRect(x: 0, y: 0, width: wide, height: 520), styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
            n.title = T("set.title"); n.titleVisibility = .hidden; n.titlebarAppearsTransparent = true; n.isReleasedWhenClosed = false; n.isOpaque = false; n.backgroundColor = .clear; n.isMovableByWindowBackground = true
            let glass = NSVisualEffectView(); glass.material = .popover; glass.blendingMode = .behindWindow; glass.state = .active
            let h = NSHostingView(rootView: SettingsView(at: at) { fit($0) }); h.sizingOptions = []; h.safeAreaRegions = []; h.autoresizingMask = [.width, .height]; h.frame = glass.bounds; glass.addSubview(h)
            n.contentView = glass; n.center(); w = n
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: n, queue: .main) { _ in MainActor.assumeIsolated { w = nil; if !App.shared.busyWindows { NSApp.setActivationPolicy(.accessory) } } }
        }
        NSApp.setActivationPolicy(.regular); NSApp.activate(); w?.makeKeyAndOrderFront(nil); w?.orderFrontRegardless()
    }
    /// 每一頁高度不同，視窗跟著伸縮，上緣不動
    private static func fit(_ h: CGFloat) {
        guard let w, abs(w.frame.height - h) > 0.5 else { return }
        let f = CGRect(x: w.frame.minX, y: w.frame.maxY - h, width: wide, height: h); w.setFrame(f, display: true, animate: w.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }
    final class Where: ObservableObject { @Published var tab = Tab.general; @Published var lang = Words.now }
    static func speak() { at.lang = Words.now; w?.title = T("set.title") }
    enum Tab: String, CaseIterable, Identifiable {
        case general, keys, shelf, record, shots, about
        var id: String { rawValue }
        var name: String { T("tab.\(rawValue)") }
        var symbol: String { switch self { case .general: "gearshape"; case .keys: "command.square"; case .shelf: "cursorarrow.rays"; case .record: "video"; case .shots: "camera"; case .about: "" } }
    }
}

struct SettingsView: View {
    @ObservedObject var at: SettingsWindow.Where
    let fit: (CGFloat) -> Void
    var body: some View {
        VStack(spacing: 0) {
            Text(at.tab.name).font(.system(size: 13, weight: .semibold)).frame(height: 32)
            HStack(spacing: 4) { ForEach(SettingsWindow.Tab.allCases) { tab($0) } }.padding(.bottom, 10)
            Divider()
            Group {
                switch at.tab { case .general: General(); case .keys: Keys(); case .shelf: Thumbs(); case .record: Video(); case .shots: Shots(); case .about: About() }
            }.id(at.lang).padding(.vertical, 22).frame(width: SettingsWindow.wide)
        }.frame(width: SettingsWindow.wide).fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fit($0) }
            .frame(maxHeight: .infinity, alignment: .top).ignoresSafeArea()
    }
    private func tab(_ t: SettingsWindow.Tab) -> some View {
        let on = at.tab == t
        return Button { at.tab = t } label: {
            VStack(spacing: 4) {
                Group { if t == .about { Image(nsImage: CatIcon.menu(.usual, colour: false)).resizable().renderingMode(.template).frame(width: 23, height: 23) } else { Image(systemName: t.symbol).font(.system(size: 21, weight: .regular)) } }.frame(height: 25)
                Text(t.name).font(.system(size: 11.5, weight: on ? .medium : .regular)).lineLimit(1).fixedSize()
            }.foregroundStyle(on ? AnyShapeStyle(Color.coral) : AnyShapeStyle(.secondary)).padding(.horizontal, 7).frame(minWidth: 66).frame(height: 52).contentShape(.rect(cornerRadius: 13))
                .background { if on { Color.clear.glassEffect(.regular, in: .rect(cornerRadius: 13)) } }
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: 版面小零件

/// 一列：左邊標籤靠右，右邊選項靠左
private struct Line<V: View>: View {
    let name: String; @ViewBuilder var what: V
    init(_ n: String, @ViewBuilder _ w: () -> V) { name = n; what = w() }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(name.isEmpty ? "" : name + T("colon")).frame(width: 218, alignment: .trailing)
            VStack(alignment: .leading, spacing: 8) { what }.toggleStyle(BoxStyle())
            Spacer(minLength: 0)
        }.font(.system(size: 13))
    }
}
private struct Page<V: View>: View { @ViewBuilder var what: V; var body: some View { VStack(alignment: .leading, spacing: 14) { what } } }
/// 只有打勾的方塊用珊瑚色，下拉選單和按鈕維持中性
private struct BoxStyle: ToggleStyle { func makeBody(configuration c: Configuration) -> some View { Toggle(isOn: c.$isOn) { c.label }.toggleStyle(.checkbox).tint(.coral) } }
private struct Gap: View { var body: some View { Rectangle().fill(.separator).frame(height: 1).frame(maxWidth: .infinity).padding(.vertical, 5) } }
private func hint(_ s: String) -> some View { Text(s).font(.system(size: 11)).foregroundStyle(.secondary) }
private struct Pick<T: Hashable>: View {
    @Binding var on: T; let list: [(T, String)]
    init(_ b: Binding<T>, _ l: [(T, String)]) { _on = b; list = l }
    var body: some View { SwiftUI.Picker("", selection: $on) { ForEach(list.indices, id: \.self) { Text(list[$0].1).tag(list[$0].0) } }.labelsHidden().fixedSize().frame(minWidth: 0, alignment: .leading) }
}

// MARK: 各分頁

private struct General: View {
    @AppStorage("sound") private var sound = true
    @AppStorage("color") private var color = false
    @AppStorage("hideIcons") private var hideIcons = true
    @AppStorage("lang") private var lang = ""
    @State private var folder = Prefs.folderName
    @State private var login = SMAppService.mainApp.status == .enabled
    var body: some View {
        Page {
            Line(T("set.start")) { Toggle(T("set.login"), isOn: $login).onChange(of: login) { do { if login { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { login = SMAppService.mainApp.status == .enabled } } }
            Line(T("set.sound")) { Toggle(T("set.shutter"), isOn: $sound) }
            Line(T("set.menuBar")) { Toggle(T("set.colorCat"), isOn: $color).onChange(of: color) { App.shared.face() } }
            Line("Language") { SwiftUI.Picker("", selection: $lang) { Text("System").tag(""); Divider(); ForEach([Lang.en, .tw, .cn, .ja], id: \.rawValue) { Text($0.name).tag($0.rawValue) } }.labelsHidden().fixedSize().onChange(of: lang) { DispatchQueue.main.async { App.shared.speak() } } }
            Gap()
            Line(T("set.folder")) {
                Menu { Button(T("desktop")) { Prefs.setFolder(nil); folder = Prefs.folderName }; Button(T("set.other")) { choose() } } label: { Label(folder, systemImage: "folder.fill") }.fixedSize()
            }
            Line(T("set.icons")) { Toggle(T("set.hideIcons"), isOn: $hideIcons) }
            Gap()
            Line(T("set.after")) { hint(T("set.afterSay")) }
            After().padding(.leading, 116)
        }
    }
    private func choose() {
        let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true; p.directoryURL = Prefs.folder; p.prompt = T("set.choose")
        if p.runModal() == .OK, let u = p.url { Prefs.setFolder(u); folder = Prefs.folderName }
    }
}
/// 截圖、錄影各自勾選的小表格
private struct After: View {
    private let rows: [(String, String?, String?)] = [(T("after.card"), "card", "card.rec"), (T("after.copy"), "copy", "copy.rec"), (T("after.save"), "save", "save.rec"), (T("after.edit"), "edit", nil), (T("after.pin"), "pin", nil), (T("after.trim"), nil, "trim")]
    var body: some View {
        VStack(spacing: 0) {
            row(Text(T("after.shot")), Text(T("after.record")), T("after.what")).font(.system(size: 11.5)).foregroundStyle(.secondary); Divider()
            ForEach(rows.indices, id: \.self) { i in let r = rows[i]
                row(Tick(key: r.1), Tick(key: r.2), r.0).background(i % 2 == 1 ? Color.primary.opacity(0.045) : .clear)
            }
        }.font(.system(size: 12.5)).frame(width: 388).background(Color.primary.opacity(0.03)).clipShape(.rect(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.1)))
    }
    private func row(_ a: some View, _ b: some View, _ s: String) -> some View { HStack(spacing: 0) { a.frame(width: 74); b.frame(width: 74); Text(s).padding(.leading, 12); Spacer() }.frame(height: 27) }
    private struct Tick: View {
        let key: String?; @State private var on = false
        var body: some View {
            if let key { Toggle("", isOn: Binding { on } set: { on = $0; Prefs.d.set($0, forKey: key) }).labelsHidden().toggleStyle(BoxStyle()).onAppear { on = Prefs.on(key) } } else { Text("–").foregroundStyle(.tertiary) }
        }
    }
}
private struct Keys: View {
    @State private var turn = 0
    private let parts: [(String, String, [Act])] = [("general", "gearshape.fill", [.all, .reopen, .clip]), ("shots", "camera.fill", [.area, .last, .screen, .window, .scroll, .timer]), ("record", "video.fill", [.record])]
    var body: some View {
        VStack(alignment: .trailing, spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(parts, id: \.0) { p in
                    Label(T("tab.\(p.0)"), systemImage: p.1).font(.system(size: 13.5, weight: .semibold)).padding(.leading, 16).frame(height: 40)
                    ForEach(Array(p.2.enumerated()), id: \.element) { i, a in
                        Divider().opacity(0.6); KeyRow(act: a).padding(.leading, 41).padding(.trailing, 16).frame(height: 36).background(i % 2 == 0 ? Color.primary.opacity(0.04) : .clear)
                    }
                    if p.0 != "record" { Divider() }
                }
            }.id(turn).background(Color.primary.opacity(0.03)).clipShape(.rect(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.1)))
            Button(T("key.reset")) { for a in Act.allCases { Prefs.set(a, a == .area ? .area : a == .all ? .all : a == .clip ? .clip : nil) }; Hotkeys.shared.reload(); turn += 1 }
        }.padding(.horizontal, 24)
    }
}
private struct Thumbs: View {
    @AppStorage("right") private var right = false
    @AppStorage("dragShut") private var dragShut = true
    @AppStorage("auto") private var auto = 0
    @AppStorage("cats") private var cats = true
    @AppStorage("pinCat") private var pinCat = true
    var body: some View {
        Page {
            Line(T("th.place")) { Pick($right, [(false, T("th.left")), (true, T("th.right"))]).onChange(of: right) { Shelf.shared.arrange() } }
            Line(T("th.cats")) { Toggle(T("th.turn"), isOn: $cats) }
            Line(T("th.pinned")) { Toggle(T("th.note"), isOn: $pinCat); hint(T("th.noteSay")) }
            Gap()
            Line(T("th.auto")) { Pick($auto, [(0, T("th.never")), (10, T("th.after10")), (30, T("th.after30")), (60, T("th.after60"))]); hint(T("th.autoSay")) }
            Line(T("th.dragged")) { Toggle(T("th.shut"), isOn: $dragShut); hint(T("th.draggedSay")) }
            Line(T("th.saveButton")) { hint(T("th.saveSay", Prefs.folderName)) }
        }
    }
}
private struct Video: View {
    @AppStorage("recCursor") private var cursor = true
    @AppStorage("clicks") private var clicks = true
    @AppStorage("mic") private var mic = false
    @AppStorage("audio") private var audio = false
    @AppStorage("half") private var half = false
    @AppStorage("fps") private var fps = 60
    @AppStorage("gifWidth") private var gifWidth = 960
    var body: some View {
        Page {
            Line(T("vid.pointer")) { Toggle(T("vid.showPointer"), isOn: $cursor); Toggle(T("vid.ring"), isOn: $clicks).disabled(!cursor) }
            Line(T("set.sound")) { Toggle(T("vid.mic"), isOn: $mic); Toggle(T("vid.audio"), isOn: $audio) }
            Gap()
            Line(T("vid.video")) { Pick($fps, [30, 60].map { ($0, T("vid.fps", $0)) }); Toggle(T("vid.half"), isOn: $half) }
            Line("GIF") { Pick($gifWidth, [640, 960, 1280].map { ($0, T("vid.width", $0)) }); hint(T("vid.widthSay")) }
        }
    }
}
private struct Shots: View {
    @AppStorage("jpeg") private var jpeg = false
    @AppStorage("shadow") private var shadow = true
    @AppStorage("cursor") private var cursor = false
    @AppStorage("freeze") private var freeze = false
    @AppStorage("wait") private var wait = 5
    var body: some View {
        Page {
            Line(T("shot.format")) { Pick($jpeg, [(false, "PNG"), (true, "JPEG")]) }
            Line(T("shot.window")) { Toggle(T("shot.shadow"), isOn: $shadow) }
            Gap()
            Line(T("shot.timer")) { Pick($wait, [3, 5, 10].map { ($0, T("shot.seconds", $0)) }) }
            Line(T("vid.pointer")) { Toggle(T("shot.pointer"), isOn: $cursor) }
            Gap()
            Line(T("shot.freeze")) { Toggle(T("shot.freezeOn"), isOn: $freeze); hint(T("shot.freezeSay")) }
        }
    }
}
private struct About: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 104, height: 104)
            Text("Nyanshot").font(.system(size: 20, weight: .semibold))
            Text(T("about.version", Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")).font(.system(size: 12)).foregroundStyle(.secondary)
            Text(T("about.credit")).font(.system(size: 11)).foregroundStyle(.tertiary).padding(.top, 10)
        }.frame(maxWidth: .infinity)
    }
}
private struct KeyRow: View {
    let act: Act
    @State private var key: Key?
    @State private var on = false
    @State private var watch: Any?
    var body: some View {
        HStack {
            Text(act.name).font(.system(size: 12.5)); Spacer()
            Button { on ? stop() : start() } label: {
                Text(on ? T("key.press") : key?.label ?? T("key.set")).font(.system(size: 12, weight: key == nil || on ? .regular : .medium)).foregroundStyle(on ? AnyShapeStyle(Color.coral) : key == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                    .frame(width: 148, height: 25).background(key == nil && !on ? AnyShapeStyle(.primary.opacity(0.07)) : AnyShapeStyle(.background.opacity(0.85)), in: .rect(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(on ? Color.coral : .primary.opacity(key == nil ? 0 : 0.12)))
            }.buttonStyle(.plain).overlay(alignment: .trailing) {
                if key != nil, !on { Button { put(nil) } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 11)) }.buttonStyle(.plain).foregroundStyle(.tertiary).padding(.trailing, 7).accessibilityLabel(T("key.clear")) }
            }
        }.onAppear { key = Prefs.key(act) }.onDisappear { if on { stop() } }
    }
    private func start() {
        on = true; Hotkeys.shared.pause()
        watch = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { e in
            if e.type == .leftMouseDown { stop(); return e }
            if e.keyCode == 53 { stop(); return nil }; if let k = Key(e) { put(k); stop() } else { NSSound.beep() }; return nil
        }
    }
    private func stop() { on = false; if let watch { NSEvent.removeMonitor(watch) }; watch = nil; Hotkeys.shared.reload() }
    private func put(_ k: Key?) { key = k; Prefs.set(act, k); Hotkeys.shared.reload() }
}

/// 第一次打開：請他開放螢幕錄製
@MainActor enum Welcome {
    private static var w: NSWindow?
    static var showing: Bool { w?.isVisible == true }
    /// 開一個新的自己，開好了再做 then
    static func again(_ then: @escaping @MainActor () -> Void) {
        let c = NSWorkspace.OpenConfiguration(); c.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: c) { _, _ in
            RunLoop.main.perform(inModes: [.common, .modalPanel]) { MainActor.assumeIsolated { then() } }   // 等著結束的時候，系統跑的是 modalPanel 這一種
        }
    }
    static func show() {
        if w == nil {
            let n = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false); n.titlebarAppearsTransparent = true; n.titleVisibility = .hidden; n.isReleasedWhenClosed = false; n.contentView = NSHostingView(rootView: Page()); n.setContentSize(n.contentView!.fittingSize); n.center(); w = n
            #if !SELFTEST
            CGRequestScreenCaptureAccess()
            #endif
        }
        NSApp.activate(); w?.makeKeyAndOrderFront(nil)
    }
    #if SELFTEST
    static func pageForTest() -> NSView { NSHostingView(rootView: Page()) }
    #endif
    private struct Page: View {
        var body: some View {
            VStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
                Text(T("hi.title")).font(.title2.bold())
                Text(T("hi.say")).multilineTextAlignment(.center).foregroundStyle(.secondary)
                HStack { Button(T("hi.open")) { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!) }
                    Button(T("hi.again")) { Welcome.again { NSApp.terminate(nil) } }.buttonStyle(.borderedProminent).tint(.coral) }.padding(.top, 4)
            }.padding(.horizontal, 44).padding(.top, 40).padding(.bottom, 28).fixedSize()
        }
    }
}
