import AppKit
import AVKit

/// 剪頭尾：用系統播放器內建的剪輯條
@MainActor final class Trimmer: NSObject, NSWindowDelegate {
    static var open: [Trimmer] = []
    let item: Item; private let window: NSWindow, view = AVPlayerView(); private var watch: NSKeyValueObservation?, over = false
    static func open(_ t: Item) { let w = Trimmer(t); open.append(w); NSApp.setActivationPolicy(.regular); NSApp.activate(); w.window.makeKeyAndOrderFront(nil) }
    private init(_ t: Item) {
        item = t; let z = t.thumb.map { CGSize(width: $0.width, height: $0.height) } ?? CGSize(width: 16, height: 10), v = t.home.visibleFrame, k = min(v.width * 0.6 / z.width, v.height * 0.66 / z.height)
        let s = CGSize(width: max(560, z.width * k), height: max(320, z.height * k))
        window = NSWindow(contentRect: CGRect(x: v.midX - s.width / 2, y: v.midY - s.height / 2, width: s.width, height: s.height), styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        super.init(); window.title = T("trim"); window.isReleasedWhenClosed = false; window.delegate = self; view.controlsStyle = .inline; view.allowsVideoFrameAnalysis = false; window.contentView = view   // 播放器預設會找畫面裡的文字，用不到
        let p = AVPlayer(url: t.file); view.player = p
        watch = p.currentItem?.observe(\.status, options: [.new, .initial]) { [weak self] i, _ in if i.status == .readyToPlay { Task { @MainActor in self?.begin() } } }
    }
    private func begin() {
        watch = nil
        Task {
            for _ in 0..<40 where !view.canBeginTrimming { try? await Task.sleep(for: .milliseconds(50)) }
            guard view.canBeginTrimming else { return }
            view.beginTrimming { [weak self] r in MainActor.assumeIsolated { r == .okButton ? self?.cut() : self?.window.close() } }
        }
    }
    private func cut() {
        guard let i = view.player?.currentItem else { return }
        let a = i.reversePlaybackEndTime.isValid ? i.reversePlaybackEndTime : .zero, b = i.forwardPlaybackEndTime.isValid ? i.forwardPlaybackEndTime : i.duration
        over = true; let t = item; window.close()
        Task {
            do { let u = try await Movie.cut(t.file, CMTimeRange(start: a, end: b)), n = Item(file: u, kind: .video); n.home = t.home; n.seconds = (b - a).seconds; n.thumb = await Movie.cover(u); Shelf.shared.add(n) }
            catch { Shelf.shared.add(t); App.shared.sorry(T("err.trim"), error.localizedDescription) }
        }
    }
    #if SELFTEST
    func closeForTest() { window.close() }
    #endif
    func windowWillClose(_ n: Notification) {
        view.player?.pause(); view.player = nil; if !over { Shelf.shared.add(item) }; Self.open.removeAll { $0 === self }
        if Self.open.isEmpty, !App.shared.busyWindows { NSApp.setActivationPolicy(.accessory) }
    }
}
