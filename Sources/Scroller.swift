import AppKit
import ScreenCaptureKit
import SwiftUI

/// 長截圖：邊捲邊收畫面，交給 macshot 的拼接程式接成一張
@MainActor final class Scroller: ObservableObject {
    static let shared = Scroller()
    @Published fileprivate(set) var peek: CGImage?
    @Published fileprivate(set) var size = CGSize.zero
    @Published fileprivate(set) var note = T("scroll.hint")
    @Published private(set) var auto = false
    @Published private(set) var paused = false   // 滑鼠離開框了
    private var glue: Glue?, bar: Hud?, side: Hud?, screen: NSScreen!, rect = CGRect.zero, roll: Task<Void, Never>?, asking: Task<Void, Never>?
    #if SELFTEST
    static var post: ((CGEvent) -> Void)?, mouse: (() -> CGPoint)?   // 測試時直接送給自己的視窗
    #endif
    var running: Bool { glue != nil }

    func begin(_ r: CGRect, _ s: NSScreen) {
        rect = r; screen = s; peek = nil; size = r.size; note = T("scroll.hint")
        bar = Hud(ScrollBar(s: self)); bar!.place(under: r, on: s); bar!.orderFrontRegardless(); placeSide()
        Task {
            try? await Task.sleep(for: .milliseconds(80))
            do {
                let g = Glue(scale: s.backingScaleFactor); g.news = { [weak g] p, z, n in let me = Scroller.shared; if g != nil, me.glue === g { me.hear(p, z, n) } }
                try await g.start(try Shooter.filter(try await Shooter.look(), s, hideIcons: true), r); if bar == nil { await g.stop() } else { glue = g }
            } catch { close(); App.shared.sorry(T("err.scroll"), error.localizedDescription) }
        }
    }
    private func hear(_ p: CGImage?, _ z: CGSize, _ n: Glue.State) {
        if let p { peek = p; size = z; if side?.alphaValue == 0, asking == nil, AccessWindow.window == nil { side?.alphaValue = 1 } }
        switch n { case .good: note = "\(Int(size.width)) × \(Int(size.height))"; case .lost: note = T("scroll.fast"); case .full: note = T("scroll.full"); stopRoll(); case .still: break }
    }
    /// 旁邊的小預覽：右邊放不下就放左邊，都放不下就放在框裡。先放好（看不見），拍的時候才排除得掉
    private func placeSide() {
        let w: CGFloat = 136, right = rect.maxX + 12 + w < screen.frame.width, left = rect.minX - 12 - w > 4, inner = !right && !left
        let h = min(max(200, inner ? rect.height * 0.5 : rect.height), 420), x = right ? rect.maxX + 12 : left ? rect.minX - 12 - w : rect.maxX - 12 - w
        let p = Hud(Peek(s: self).frame(width: w, height: h)); p.setFrame(screen.global(CGRect(x: x, y: inner ? rect.minY + 12 : max(44, rect.midY - h / 2), width: w, height: h)), display: true)
        p.alphaValue = 0; p.ignoresMouseEvents = true; p.orderFrontRegardless(); side = p
    }
    func toggleAuto() {
        if auto { stopRoll(); return }; guard asking == nil else { return }
        let t = Access.under(middle); if Access.ok(t) { go(); return }
        if Access.listed, let t, t.id != nil { ask(t) } else { choose(t) }
    }
    /// 捲動時停下，接好的留著；沒在捲，還沒接到東西才整個取消
    func escape() { if auto { stopRoll() } else if asking == nil, size.height <= rect.height + 1 { cancel() } }
    private var origin: CGPoint { CGDisplayBounds(screen.id).origin }
    private var middle: CGPoint { CGPoint(x: origin.x + rect.midX, y: origin.y + rect.midY) }
    /// 問權限時把框和按鈕收起來，也先不收畫面，免得把詢問視窗接進去
    private func hide(_ y: Bool) { glue?.hold(y); Picker.shared.veil(!y); bar?.alphaValue = y ? 0 : 1; bar?.ignoresMouseEvents = y; side?.alphaValue = y || peek == nil ? 0 : 1 }
    private func choose(_ t: Access.Target?) {
        hide(true)
        AccessWindow.show(t) { [weak self] p in
            guard let self, self.running else { return }
            if p == .no { self.hide(false) } else if self.size.height > self.rect.height + 1 { self.done() } else { self.cancel() }   // 要去系統設定，先收起來；接到一半的留著
        }
    }
    /// 已經在系統設定的清單裡：可能設成每次先問，請系統問；系統沒問就是還沒加這個 App
    private func ask(_ t: Access.Target) {
        asking = Task {
            defer { asking = nil }; glue?.hold(true); Access.ask(t); var seen = false, quiet = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100)); let up = Access.dialog; if up { if !seen { seen = true; hide(true) }; quiet = 0 } else { quiet += 1 }
                if !up, Access.ok(t) { if seen { try? await Task.sleep(for: .milliseconds(500)) }; guard !Task.isCancelled else { return }; hide(false); go(); return }   // 等詢問視窗淡出
                if quiet > 10 { break }
            }
            guard !Task.isCancelled else { return }; hide(false); if seen { note = T("scroll.byHand") } else { choose(t) }
        }
    }
    /// 只在滑鼠還在框裡時捲，位置用滑鼠現在的位置：送別的位置，系統會把滑鼠拉過去
    private func go() {
        auto = true; paused = false; Hotkeys.shared.esc { [weak self] in self?.escape() }
        let from = CGEventSource(stateID: .hidSystemState); from?.localEventsSuppressionInterval = 0
        #if SELFTEST
        if Self.mouse == nil { CGWarpMouseCursorPosition(middle) }
        #else
        CGWarpMouseCursorPosition(middle)
        #endif
        CGAssociateMouseAndMouseCursorPosition(1)
        roll = Task {
            var idle = 0, seen = size.height; let first = seen
            while !Task.isCancelled, auto {
                guard glue?.started == true else { try? await Task.sleep(for: .milliseconds(33)); continue }   // 第一張還沒到
                if inside {
                    if paused { paused = false; idle = 0 }
                    if let e = CGEvent(scrollWheelEvent2Source: from, units: .pixel, wheelCount: 1, wheel1: -Int32(max(10, min(40, rect.height * 0.05))), wheel2: 0, wheel3: 0) { send(e) }
                } else if !paused { paused = true }
                try? await Task.sleep(for: .milliseconds(33)); if paused { continue }
                if size.height > seen { seen = size.height; idle = 0 } else { idle += 1 }
                if idle > 55 { if seen > first || seen > rect.height + 1 { done() } else { stopRoll(); note = T("scroll.byHand") }; return }   // 捲不動了：到底了，或這裡根本捲不動
            }
        }
    }
    private var inside: Bool {
        var p = CGEvent(source: nil)?.location ?? .zero
        #if SELFTEST
        if let m = Self.mouse { p = m() }
        #endif
        let q = NSPoint(x: p.x, y: NSScreen.screens[0].frame.maxY - p.y)
        return rect.offsetBy(dx: origin.x, dy: origin.y).contains(p) && bar?.frame.contains(q) != true
    }
    private func send(_ e: CGEvent) {
        #if SELFTEST
        if let p = Self.post { p(e); return }
        #endif
        e.post(tap: .cgSessionEventTap)
    }
    private func stopRoll() { if auto { Hotkeys.shared.esc(nil) }; auto = false; paused = false; roll?.cancel(); roll = nil }
    private func close() { stopRoll(); asking?.cancel(); asking = nil; bar?.orderOut(nil); side?.orderOut(nil); bar = nil; side = nil; glue = nil; Picker.shared.release() }
    func cancel() { let g = glue; close(); Task { await g?.stop() } }
    func done() {
        guard let g = glue else { cancel(); return }; let s = screen!; close()
        Task { await g.stop(); if let i = await g.result() { Shooter.click(); let t = Item(image: i, scale: s.backingScaleFactor); t.home = s; App.shared.deliver(t) } }
    }
}

/// 收畫面和拼接都在背景
final class Glue: NSObject, SCStreamOutput, @unchecked Sendable {
    enum State { case good, still, lost, full }
    private let scale: CGFloat, intake = DispatchQueue(label: "nyanshot.scroll.in", qos: .userInteractive), work = DispatchQueue(label: "nyanshot.scroll", qos: .userInitiated), lock = NSLock()
    private var stream: SCStream?, line: [CGImage] = [], busy = false, stitch: ScrollCaptureStitcher?, miss = 0, shown = Date.distantPast, full = false, held = false, latest: CGImage?
    private let space = CGColorSpace(name: CGColorSpace.displayP3)!
    var news: @MainActor (CGImage?, CGSize, State) -> Void = { _, _, _ in }
    private static let most = 40000
    init(scale: CGFloat) { self.scale = scale }

    func start(_ f: SCContentFilter, _ r: CGRect) async throws {
        let c = SCStreamConfiguration(); c.sourceRect = r; c.width = Int((r.width * scale).rounded()); c.height = Int((r.height * scale).rounded()); c.pixelFormat = kCVPixelFormatType_32BGRA; c.colorSpaceName = CGColorSpace.displayP3
        c.minimumFrameInterval = CMTime(value: 1, timescale: 40); c.queueDepth = 5; c.showsCursor = false; c.captureResolution = .best
        let s = SCStream(filter: f, configuration: c, delegate: nil); try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: intake); stream = s; try await s.startCapture()
    }
    func stop() async { try? await stream?.stopCapture(); stream = nil }
    func result() async -> CGImage? { await withCheckedContinuation { c in work.async { while self.step() {}; if let l = self.latest, !self.full { self.stitch?.flush(l) }; c.resume(returning: self.stitch?.finish()) } } }

    func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of t: SCStreamOutputType) {
        guard let a = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first, let n = a[.status] as? Int, SCFrameStatus(rawValue: n) == .complete, let p = b.imageBuffer, let i = copy(p) else { return }
        feed(i)
    }
    /// 收到第一張了：在這之前就捲，最上面會少一截
    var started: Bool { lock.lock(); defer { lock.unlock() }; return latest != nil }
    func hold(_ y: Bool) { lock.lock(); held = y; if y { line.removeAll() }; lock.unlock() }
    /// 拼接跟不上時最多排 8 張，再多就換掉最後一張，永遠留著最新的
    func feed(_ i: CGImage) {
        lock.lock(); if held { lock.unlock(); return }; if line.count >= 8 { line.removeLast() }; line.append(i); let go = !busy; busy = true; lock.unlock()
        if go { work.async { while self.step() {} } }
    }
    private func step() -> Bool {
        lock.lock(); guard !line.isEmpty else { busy = false; lock.unlock(); return false }; let i = line.removeFirst(); latest = i; lock.unlock()
        return autoreleasepool {
            guard let g = stitch else { stitch = ScrollCaptureStitcher(firstFrame: i); return true }; guard !full else { return true }
            switch g.add(i, preferredAxis: .vertical) {
            case .appended: miss = 0; if g.length >= Self.most { full = true }; if full || Date().timeIntervalSince(shown) > 0.12 { shown = Date(); tell(g, full ? .full : .good) }
            case .noMatch: miss += 1; if miss == 6 { tell(nil, .lost) }
            case .noMovement, .pending: if miss >= 6 { tell(g, .good) }; miss = 0
            }
            return true
        }
    }
    private func tell(_ g: ScrollCaptureStitcher?, _ s: State) {
        let z = g.map { CGSize(width: $0.pixelSize.width / scale, height: $0.pixelSize.height / scale) } ?? .zero, p = g?.preview.flatMap { small($0) }, n = news
        DispatchQueue.main.async { MainActor.assumeIsolated { n(p, z, s) } }
    }
    private func small(_ i: CGImage) -> CGImage? {
        let k = min(1, 240 / CGFloat(i.width)), h = max(1, Int(CGFloat(i.height) * k)); guard let c = CGContext(data: nil, width: max(1, Int(CGFloat(i.width) * k)), height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.interpolationQuality = .low; c.draw(i, in: CGRect(x: 0, y: 0, width: c.width, height: h)); return c.makeImage()
    }
    private func copy(_ p: CVPixelBuffer) -> CGImage? {
        CVPixelBufferLockBaseAddress(p, .readOnly); defer { CVPixelBufferUnlockBaseAddress(p, .readOnly) }
        let w = CVPixelBufferGetWidth(p), h = CVPixelBufferGetHeight(p), row = CVPixelBufferGetBytesPerRow(p); guard let b = CVPixelBufferGetBaseAddress(p), let d = CFDataCreate(nil, b.assumingMemoryBound(to: UInt8.self), row * h), let v = CGDataProvider(data: d) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: row, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: v, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

#if SELFTEST
extension Scroller { var gotOne: Bool { glue?.started ?? false }; func barForTest(_ s: String, on: Bool = false, out: Bool = false) -> NSView { note = s; auto = on; paused = out; return NSHostingView(rootView: ScrollBar(s: self).background(Color(white: 0.17))) } }
#endif
private struct ScrollBar: View {
    @ObservedObject var s: Scroller
    /// 留給最長的那一句，換句子時整條才不會跳
    private static var room: CGFloat {
        func w(_ k: String, _ f: NSFont) -> CGFloat { ceil((T("scroll.\(k)") as NSString).size(withAttributes: [.font: f]).width) }
        return (["hint", "fast", "full", "byHand"].map { w($0, .systemFont(ofSize: 12, weight: .medium)) } + ["how", "paused"].map { w($0, .systemFont(ofSize: 11)) }).max()! + 8
    }
    var body: some View {
        HStack(spacing: 6) {
            Button { s.cancel() } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white.opacity(0.75)).frame(width: 28, height: 30).contentShape(Rectangle()) }.buttonStyle(.plain).help(T("discard")).accessibilityLabel(T("discard"))
            VStack(spacing: 1) {
                Text(s.note).font(.system(size: 12, weight: .medium).monospacedDigit()).foregroundStyle(.white.opacity(0.85))
                if s.auto { Text(T(s.paused ? "scroll.paused" : "scroll.how")).font(.system(size: 11)).foregroundStyle(s.paused ? Color.coral : .white.opacity(0.6)) }
            }.frame(width: Self.room, height: 30)
            Big(name: s.auto ? T("scroll.halt") : T("scroll.auto"), symbol: s.auto ? "pause.fill" : "arrow.down", fill: .white.opacity(0.2)) { s.toggleAuto() }
            Big(name: T("scroll.done"), symbol: "checkmark") { s.done() }
        }.padding(7).fixedSize()
    }
}
private struct Peek: View {
    @ObservedObject var s: Scroller
    var body: some View {
        GeometryReader { g in   // 永遠看得到最新接上的那一段
            if let i = s.peek { let h = g.size.width * CGFloat(i.height) / CGFloat(i.width); Image(decorative: i, scale: 1).resizable().frame(width: g.size.width, height: h).offset(y: min(0, g.size.height - h)) }
        }.clipShape(RoundedRectangle(cornerRadius: 8)).padding(6)
    }
}
