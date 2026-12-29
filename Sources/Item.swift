import AppKit
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

/// 一張截圖或一段錄影。檔案先放在暫存資料夾，拖出去、儲存都用它；放超過一天就清掉。
@MainActor final class Item {
    enum Kind { case image, video, gif }
    let kind: Kind, url: URL, scale: CGFloat
    private(set) var image: CGImage?                     // 現在的樣子（標註已經畫上去）
    var thumb: CGImage?, seconds = 0.0
    var base: CGImage?, marks: [Mark] = [], crop: CGRect? // 再打開標註時還能改
    var home: NSScreen = .underMouse
    lazy var cat = Note.Cat.next()                        // 縮圖和釘上去的是同一隻
    private let writing = DispatchGroup()

    /// ~/Library/Caches/識別碼。沒放在沙盒容器裡：拖到別的 App 時，對方讀容器裡的檔案可能會被系統攔下來問
    static let cache = Prefs.home.appending(path: "Library/Caches/\(Bundle.main.bundleIdentifier!)")
    static func fresh(_ name: String, _ ext: String) -> URL {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let dir = cache.appending(path: UUID().uuidString); try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appending(path: "\(name) \(f.string(from: Date())).\(ext)")
    }
    private static var broom: Timer?
    /// 打開時清一次，之後開著也每小時清一次
    static func tidy(every n: Double = 3600) {
        sweep(); broom?.invalidate(); let t = Timer(timeInterval: n, repeats: true) { _ in MainActor.assumeIsolated { sweep() } }; t.tolerance = n / 6; RunLoop.main.add(t, forMode: .common); broom = t
    }
    /// 清掉放超過一天的。還在畫面上的縮圖、正在標註或剪的不動，錄影中也不清；收起來的過了一天也不能再找回
    static func sweep() {
        guard !Recorder.shared.running else { return }
        let fm = FileManager.default, old = Date(timeIntervalSinceNow: -86400), busy = Set((Shelf.shared.cards.map(\.item) + Editor.open.map(\.desk.item) + Trimmer.open.map(\.item)).map { folder($0.url) })
        for u in (try? fm.contentsOfDirectory(at: cache, includingPropertiesForKeys: [.creationDateKey])) ?? [] where UUID(uuidString: u.lastPathComponent) != nil && !busy.contains(folder(u.appending(path: "x"))) {
            if let d = try? u.resourceValues(forKeys: [.creationDateKey]).creationDate, d < old { try? fm.removeItem(at: u) }
        }
        Shelf.shared.forget { !fm.fileExists(atPath: $0.url.path) }
    }
    private static func folder(_ u: URL) -> String { u.deletingLastPathComponent().lastPathComponent }

    init(image: CGImage, scale: CGFloat) {
        kind = .image; self.scale = scale; url = Self.fresh(T("file.shot"), Prefs.on("jpeg") ? "jpg" : "png"); put(image)
    }
    init(file: URL, kind: Kind, scale: CGFloat = 1) { url = file; self.kind = kind; self.scale = scale }

    func put(_ i: CGImage) {
        image = i; thumb = Pic.thumb(i)
        let u = url, s = scale
        writing.enter(); DispatchQueue.global(qos: .userInitiated).async { [writing] in Pic.write(i, scale: s, to: u); writing.leave() }
    }
    /// 檔案寫好了才給
    var file: URL { writing.wait(); return url }
    /// 收起來時放掉大圖，找回來時再從檔案讀
    func rest() { image = nil; base = nil; marks = []; crop = nil }
    func wake() { if kind == .image, image == nil { image = Pic.read(file) } }

    func copy() {
        let p = NSPasteboard.general; p.clearContents()
        if kind == .image, let d = Pic.png(self) { p.setData(d, forType: .png) } else { p.writeObjects([file as NSURL]) }
    }
    @discardableResult func save(to folder: URL = Prefs.folder) -> URL? {
        let fm = FileManager.default, src = file, stem = src.deletingPathExtension().lastPathComponent
        var to = folder.appending(path: src.lastPathComponent), n = 2
        while fm.fileExists(atPath: to.path) { to = folder.appending(path: "\(stem) (\(n)).\(src.pathExtension)"); n += 1 }
        do { try fm.copyItem(at: src, to: to); return to } catch { App.shared.sorry(T("err.save", Prefs.folderName), T("err.saveSay")); return nil }
    }
    func saveAs() {
        let p = NSSavePanel(); p.nameFieldStringValue = file.lastPathComponent; p.allowedContentTypes = [UTType(filenameExtension: url.pathExtension) ?? .data]
        NSApp.activate(); guard p.runModal() == .OK, let to = p.url else { return }
        try? FileManager.default.removeItem(at: to); try? FileManager.default.copyItem(at: file, to: to)
    }
}

enum Pic {
    static func write(_ i: CGImage, scale: CGFloat, to u: URL) {
        let jpg = u.pathExtension == "jpg"
        guard let d = CGImageDestinationCreateWithURL(u as CFURL, (jpg ? UTType.jpeg : .png).identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(d, i, [kCGImagePropertyDPIWidth: 72 * scale, kCGImagePropertyDPIHeight: 72 * scale, kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        CGImageDestinationFinalize(d)
    }
    @MainActor static func png(_ t: Item) -> Data? {
        if t.url.pathExtension == "png" { return try? Data(contentsOf: t.file) }
        t.wake(); guard let i = t.image else { return nil }
        let m = NSMutableData(); guard let d = CGImageDestinationCreateWithData(m, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(d, i, [kCGImagePropertyDPIWidth: 72 * t.scale, kCGImagePropertyDPIHeight: 72 * t.scale] as CFDictionary)
        return CGImageDestinationFinalize(d) ? m as Data : nil
    }
    static func read(_ u: URL) -> CGImage? {
        CGImageSourceCreateWithURL(u as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) }
    }
    /// 卡片用的小圖；很長的長截圖只取最上面那段（比卡片的上限再多一點）
    static func thumb(_ i: CGImage, width: CGFloat = 480) -> CGImage? {
        let w = CGFloat(i.width), h = min(CGFloat(i.height), w * 2.4), part = i.cropping(to: CGRect(x: 0, y: 0, width: w, height: h)) ?? i, k = min(1, width / w)
        guard let c = CGContext(data: nil, width: max(1, Int(w * k)), height: max(1, Int(h * k)), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.displayP3)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.interpolationQuality = .high; c.draw(part, in: CGRect(x: 0, y: 0, width: c.width, height: c.height)); return c.makeImage()
    }
}
