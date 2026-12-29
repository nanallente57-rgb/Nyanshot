import AppKit
import ScreenCaptureKit

/// 畫在別人畫面上的視窗（選取框、控制列、縮圖卡片）。截圖和錄影都會跳過它們；標註視窗和釘住的圖不算，照樣拍得到。
class Ghost: NSPanel {
    static var ids: Set<CGWindowID> { Set(NSApp.windows.compactMap { $0 is Ghost && $0.windowNumber > 0 ? CGWindowID(exactly: $0.windowNumber) : nil }) }
    init(_ r: CGRect, level l: NSWindow.Level = .screenSaver) {
        super.init(contentRect: r, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = l; isOpaque = false; backgroundColor = .clear; hasShadow = false; isReleasedWhenClosed = false; hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]; animationBehavior = .none
    }
    override var canBecomeKey: Bool { true }
    override func sendEvent(_ e: NSEvent) { if e.type == .leftMouseDown { Safety.shared.got(e) }; super.sendEvent(e) }
    override func constrainFrameRect(_ r: NSRect, to s: NSScreen?) -> NSRect { r }
}

enum Oops: LocalizedError {
    case gone, empty
    var errorDescription: String? { T(self == .gone ? "err.gone" : "err.empty") }
}

@MainActor final class Shooter {
    static let shared = Shooter()
    private static let none = CGColor(gray: 0, alpha: 0)   // 設定不會留住顏色，要自己留著
    private var ready: Task<SCShareableContent, Error>?

    /// 一按快速鍵就先問好畫面上有什麼，放開滑鼠時就不用等
    func warm() { ready = Task { try await Self.look() } }
    static func look() async throws -> SCShareableContent { try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true) }

    static func filter(_ c: SCShareableContent, _ screen: NSScreen, hideIcons: Bool) throws -> SCContentFilter {
        guard let d = c.displays.first(where: { $0.displayID == screen.id }) ?? c.displays.first else { throw Oops.empty }
        let mine = Ghost.ids, icon = Int(CGWindowLevelForKey(.desktopIconWindow))
        return SCContentFilter(display: d, excludingWindows: c.windows.filter { mine.contains($0.windowID) || (hideIcons && $0.windowLayer == icon && $0.owningApplication?.bundleIdentifier == "com.apple.finder") })
    }

    /// r 是螢幕左上角起算的點
    func area(_ r: CGRect, _ screen: NSScreen) async throws -> CGImage {
        let c = if let ready, let c = try? await ready.value { c } else { try await Self.look() }
        ready = nil
        let s = screen.backingScaleFactor, g = SCStreamConfiguration()
        g.sourceRect = r; g.width = max(1, Int((r.width * s).rounded())); g.height = max(1, Int((r.height * s).rounded()))
        g.showsCursor = Prefs.on("cursor"); g.captureResolution = .best
        return try await SCScreenshotManager.captureImage(contentFilter: try Self.filter(c, screen, hideIcons: Prefs.on("hideIcons")), configuration: g)
    }

    func window(_ id: CGWindowID) async throws -> (CGImage, CGFloat) {
        ready = nil
        guard let w = try await Self.look().windows.first(where: { $0.windowID == id }) else { throw Oops.gone }
        let f = SCContentFilter(desktopIndependentWindow: w), g = SCStreamConfiguration(), s = CGFloat(f.pointPixelScale)
        g.ignoreShadowsSingleWindow = true; g.showsCursor = false; g.captureResolution = .best; g.backgroundColor = Self.none; g.shouldBeOpaque = false
        g.width = Int((f.contentRect.width * s).rounded()); g.height = Int((f.contentRect.height * s).rounded())
        let i = try await SCScreenshotManager.captureImage(contentFilter: f, configuration: g)
        return (Prefs.on("shadow") ? Self.shadowed(i, s) : i, s)
    }
    /// 系統帶陰影拍會把視窗縮小、變糊，所以陰影自己畫
    private static func shadowed(_ i: CGImage, _ s: CGFloat) -> CGImage {
        let m = 48 * s, w = CGFloat(i.width), h = CGFloat(i.height)
        guard let c = CGContext(data: nil, width: Int(w + m * 2), height: Int(h + m * 2), bitsPerComponent: 8, bytesPerRow: 0, space: i.colorSpace ?? CGColorSpace(name: CGColorSpace.displayP3)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return i }
        c.setShadow(offset: CGSize(width: 0, height: -14 * s), blur: 40 * s, color: CGColor(gray: 0, alpha: 0.5)); c.draw(i, in: CGRect(x: m, y: m + 4 * s, width: w, height: h)); return c.makeImage() ?? i
    }

    // MARK: 滑鼠底下是哪個視窗

    struct Win { let id: CGWindowID, frame: CGRect, name: String }
    /// 由前到後；frame 是全域左上角起算
    static func windows() -> [Win] {
        let mine = Ghost.ids
        return (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []).compactMap { w in
            guard let id = w[kCGWindowNumber as String] as? CGWindowID, !mine.contains(id), let layer = w[kCGWindowLayer as String] as? Int, (0..<20).contains(layer) || layer == 101,
                  !(layer == 101 && w[kCGWindowOwnerPID as String] as? pid_t == getpid()),   // 自己剛收起來的選單不算
                  (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.05, let b = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b), r.width > 40, r.height > 40 else { return nil }
            return Win(id: id, frame: r, name: w[kCGWindowOwnerName as String] as? String ?? "")
        }
    }

    static func click() {
        guard Prefs.on("sound") else { return }
        shutter?.stop(); shutter?.play()
    }
    private static let shutter = NSSound(contentsOfFile: "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/Screen Capture.aif", byReference: true)
}
