import AppKit
import SwiftUI

/// 自動捲要替他送捲動，得先問過。macOS 27.3 起可以在系統設定只挑幾個 App，之前的系統只能全部允許。
/// 還沒加進清單時系統不會跳視窗問；加了、又設成每次先問，才會
@MainActor enum Access {
    struct Target { let id: String?, name: String }
    /// 27.3 才有的選項，舊系統查不到
    private static let one = name("kAXTrustedCheckOptionTargetBundleIdentifier"), all = name("kAXTrustedCheckTargetAllApplications")
    private static func name(_ s: String) -> String? { dlsym(UnsafeMutableRawPointer(bitPattern: -2), s).map { $0.assumingMemoryBound(to: CFString.self).pointee as String } }
    #if SELFTEST
    static var fake: (ok: () -> Bool, listed: () -> Bool, ask: () -> Void, dialog: () -> Bool)?, old = false
    #else
    static let old = false
    #endif
    static var each: Bool { one != nil && !old }
    /// 系統設定裡那一頁，三代系統三個名字
    static var page: String { each ? T("ax.page273") : ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion: 27, minorVersion: 0, patchVersion: 0)) ? T("ax.page27") : T("ax.page26") }

    /// 能不能替他捲這個 App；隨時會變，每次都重問
    static func ok(_ t: Target?) -> Bool {
        #if SELFTEST
        if let fake { return fake.ok() }
        #endif
        guard each, let one, let all else { return CGPreflightPostEventAccess() || AXIsProcessTrusted() }   // 前者只記得打開時的答案，後者是現在的
        return [t?.id, all].contains { $0.map { AXIsProcessTrustedWithOptions([one: $0] as CFDictionary) } ?? false }
    }
    /// 已經加進清單了，至少挑過一個 App（不一定是現在這個）
    static var listed: Bool {
        #if SELFTEST
        if let fake { return fake.listed() }
        #endif
        return each && AXIsProcessTrusted()
    }
    /// 請系統問他要不要允許這個 App
    static func ask(_ t: Target) {
        #if SELFTEST
        if let fake { fake.ask(); return }
        #endif
        if let one, let i = t.id { _ = AXIsProcessTrustedWithOptions([one: i, kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) }
    }
    /// 系統的詢問視窗是不是還在畫面上
    static var dialog: Bool {
        #if SELFTEST
        if let fake { return fake.dialog() }
        #endif
        return windows().contains { $0.owner == "universalAccessAuthWarn" }
    }
    private static func windows() -> [(pid: pid_t, owner: String, layer: Int, box: CGRect, alpha: Double)] {
        (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]] ?? []).compactMap { w in
            guard let p = w[kCGWindowOwnerPID] as? pid_t, let b = w[kCGWindowBounds] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b) else { return nil }
            return (p, w[kCGWindowOwnerName] as? String ?? "", w[kCGWindowLayer] as? Int ?? 0, r, w[kCGWindowAlpha] as? Double ?? 1)
        }
    }
    /// 框底下是哪個 App：由前往後第一個蓋到這一點的視窗（選單列、瀏海工具那種浮在上面的不算）
    static func under(_ p: CGPoint) -> Target? {
        #if SELFTEST
        if fake != nil { return Target(id: "test", name: "Safari") }
        #endif
        guard let w = windows().first(where: { $0.pid != getpid() && (0..<20).contains($0.layer) && $0.alpha > 0 && $0.box.contains(p) }) else { return nil }
        let a = NSRunningApplication(processIdentifier: w.pid); return Target(id: a?.bundleIdentifier, name: a?.localizedName ?? w.owner)
    }
}

/// 讓他自己選：只允許挑的 App、允許所有 App，或是自己捲。前兩種都要到系統設定加，這裡一步一步寫給他看
@MainActor final class AccessWindow: NSObject, NSWindowDelegate {
    enum Pick { case one, all, no }
    private static var now: AccessWindow?
    static var window: NSWindow? { now?.w }
    private let w: NSWindow, m: Model, then: (Pick) -> Void; private var watch: Timer?, said = false
    @MainActor final class Model: ObservableObject { let t: Access.Target?; @Published var step = 0; var one = false; var pick: (Pick) -> Void = { _ in }; init(_ t: Access.Target?) { self.t = t } }

    static func show(_ t: Access.Target?, then: @escaping (Pick) -> Void) { now?.w.close(); now = AccessWindow(t, then) }
    private init(_ t: Access.Target?, _ f: @escaping (Pick) -> Void) {
        m = Model(t); then = f
        w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false); super.init()
        w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden; w.isReleasedWhenClosed = false; w.level = .floating; w.delegate = self
        m.pick = { [weak self] in self?.pick($0) }; w.contentView = NSHostingView(rootView: Page(m: m)); w.setContentSize(w.contentView!.fittingSize); w.center()
        NSApp.activate(); w.makeKeyAndOrderFront(nil)
    }
    private func tell(_ p: Pick) { if !said { said = true; then(p) } }
    private func pick(_ p: Pick) {
        switch p {
        case .no: tell(p); w.close()
        case _ where m.step > 0: w.close(); App.shared.take(.scroll)
        case .one, .all:
            tell(p); m.one = p == .one; m.step = 1; fit(); let had = Access.listed, t = m.one ? m.t : nil
            #if SELFTEST
            if Access.fake == nil { open() }
            #else
            open()
            #endif
            watch = .scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { guard let self, Access.ok(t) || (t != nil && !had && Access.listed) else { return }; self.watch?.invalidate(); self.m.step = 2; self.fit() } }
        }
    }
    /// 靠右邊放，別擋住系統設定
    private func fit() {
        DispatchQueue.main.async { [self] in
            w.setContentSize(w.contentView!.fittingSize); guard let v = (w.screen ?? .main)?.visibleFrame else { return }
            w.setFrameOrigin(CGPoint(x: v.maxX - w.frame.width - 24, y: v.midY - w.frame.height / 2))
        }
    }
    private func open() { CGRequestPostEventAccess(); NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!) }
    func windowWillClose(_ n: Notification) { watch?.invalidate(); tell(.no); if Self.now === self { Self.now = nil } }

    #if SELFTEST
    static func pressForTest(_ p: Pick) { now?.pick(p) }
    static var stepForTest: Int { now?.m.step ?? -1 }
    static func pageForTest(_ step: Int, _ name: String, one: Bool = false) -> NSView { let m = Model(.init(id: "x", name: name)); m.step = step; m.one = one; return NSHostingView(rootView: Page(m: m).background(Color(nsColor: .windowBackgroundColor))) }
    #endif
    private struct Page: View {
        @ObservedObject var m: Model
        var body: some View {
            VStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72)
                switch m.step {
                case 0:
                    Text(T("ax.title")).font(.title2.bold())
                    Text(Access.each ? T("ax.say") : String(T("ax.say").prefix { $0 != "\n" })).multilineTextAlignment(.center).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: 8) {
                        if Access.each, let t = m.t, t.id != nil { choice(T("ax.one"), T("ax.oneSay", t.name)) { m.pick(.one) } }
                        choice(T("ax.all"), T("ax.allSay")) { m.pick(.all) }
                    }
                    Button(T("ax.no")) { m.pick(.no) }.buttonStyle(.plain).foregroundStyle(.secondary).keyboardShortcut(.cancelAction)
                case 1:
                    Text(T(m.one ? "ax.one" : "ax.all")).font(.title2.bold())
                    Text(Access.each ? T("ax.steps273", Access.page) + "\n" + T(m.one ? "ax.step3one" : "ax.step3all", m.t?.name ?? "") : T("ax.steps", Access.page)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                    Button(T("ax.go")) { m.pick(.all) }
                default:
                    Text(T("ax.done")).font(.title2.bold())
                    Button(T("ax.go")) { m.pick(.all) }.buttonStyle(.borderedProminent).tint(.coral)
                }
            }.frame(width: 320).padding(.horizontal, 30).padding(.top, 34).padding(.bottom, 24)
        }
        private func choice(_ s: String, _ small: String, _ f: @escaping () -> Void) -> some View {
            Button(action: f) {
                VStack(alignment: .leading, spacing: 3) { Text(s).fontWeight(.semibold).lineLimit(1); Text(small).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.vertical, 10).background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 10)).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
    }
}
