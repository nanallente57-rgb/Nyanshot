import AppKit
import AVFoundation
import ScreenCaptureKit
import SwiftUI

/// 把畫面和聲音寫成 mp4。暫停時丟掉畫面，並把後面的時間往前挪。
final class Tape: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    struct Plan { var filter: SCContentFilter, rect: CGRect, scale: CGFloat, fps: Int, mic: Bool, audio: Bool, cursor: Bool, clicks: Bool }
    let url: URL, size: CGSize
    private let q = DispatchQueue(label: "nyanshot.tape", qos: .userInitiated)
    private var stream: SCStream!, writer: AVAssetWriter, video: AVAssetWriterInput, sound: AVAssetWriterInput?, voice: AVAssetWriterInput?
    private var begun = false, over = false, last: CMSampleBuffer?, lastTime = CMTime.invalid, lost = CMTime.zero, held: CMTime?
    var broke: (Error) -> Void = { _ in }
    private static func now() -> CMTime { CMClockGetTime(CMClockGetHostTimeClock()) }

    init(_ p: Plan, to u: URL) throws {
        url = u; let even = { (v: CGFloat) in max(2, Int((v * p.scale / 2).rounded()) * 2) }, w = even(p.rect.width), h = even(p.rect.height); size = CGSize(width: w, height: h)
        writer = try AVAssetWriter(outputURL: u, fileType: .mp4); writer.shouldOptimizeForNetworkUse = true
        let big = w > 4096 || h > 4096 || w * h > 4096 * 2304   // 太大的 H.264 裝不下，改 HEVC
        let rate = min(40_000_000, max(2_000_000, Int(Double(w * h) * Double(p.fps).squareRoot() * 0.65)))
        var comp: [String: Any] = [AVVideoAverageBitRateKey: rate, AVVideoExpectedSourceFrameRateKey: p.fps, AVVideoMaxKeyFrameIntervalDurationKey: 2]
        if !big { comp[AVVideoProfileLevelKey] = AVVideoProfileLevelH264HighAutoLevel }
        video = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: big ? AVVideoCodecType.hevc : .h264, AVVideoWidthKey: w, AVVideoHeightKey: h, AVVideoCompressionPropertiesKey: comp,
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2]])
        video.expectsMediaDataInRealTime = true; writer.add(video)
        super.init()
        let aac = { (ch: Int) -> AVAssetWriterInput in let i = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: ch, AVEncoderBitRateKey: ch * 80000]); i.expectsMediaDataInRealTime = true; return i }
        if p.audio { sound = aac(2); writer.add(sound!) }; if p.mic { voice = aac(1); writer.add(voice!) }
        let c = SCStreamConfiguration(); c.sourceRect = p.rect; c.width = w; c.height = h; c.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(p.fps)); c.queueDepth = 8
        c.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange; c.colorSpaceName = CGColorSpace.itur_709; c.colorMatrix = CGDisplayStream.yCbCrMatrix_ITU_R_709_2
        c.showsCursor = p.cursor; c.showMouseClicks = p.cursor && p.clicks; c.captureResolution = .best
        c.capturesAudio = p.audio; c.sampleRate = 48000; c.channelCount = 2; c.excludesCurrentProcessAudio = true; c.captureMicrophone = p.mic
        stream = SCStream(filter: p.filter, configuration: c, delegate: self)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: q)
        if p.audio { try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: q) }
        if p.mic { try stream.addStreamOutput(self, type: .microphone, sampleHandlerQueue: q) }
    }
    func start() async throws { guard writer.startWriting() else { throw writer.error ?? Oops.empty }; try await stream.startCapture() }

    func stream(_ s: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of t: SCStreamOutputType) {
        guard !over, held == nil, b.isValid else { return }
        if t == .screen {
            guard let a = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first, let n = a[.status] as? Int, SCFrameStatus(rawValue: n) == .complete, b.imageBuffer != nil else { return }
            last = b; put(b, at: b.presentationTimeStamp - lost)
        } else if begun, let i = t == .audio ? sound : voice, i.isReadyForMoreMediaData, let c = Self.moved(b, by: lost) { i.append(c) }
    }
    private func put(_ b: CMSampleBuffer, at t: CMTime) {
        if !begun { begun = true; writer.startSession(atSourceTime: t) }
        guard video.isReadyForMoreMediaData, !lastTime.isValid || t > lastTime else { return }
        var i = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: t, decodeTimeStamp: .invalid), c: CMSampleBuffer?
        CMSampleBufferCreateCopyWithNewTiming(allocator: nil, sampleBuffer: b, sampleTimingEntryCount: 1, sampleTimingArray: &i, sampleBufferOut: &c)
        if let c, video.append(c) { lastTime = t }
    }
    private static func moved(_ b: CMSampleBuffer, by d: CMTime) -> CMSampleBuffer? {
        if d == .zero { return b }; var n = 0; CMSampleBufferGetSampleTimingInfoArray(b, entryCount: 0, arrayToFill: nil, entriesNeededOut: &n)
        var i = [CMSampleTimingInfo](repeating: .init(), count: n); CMSampleBufferGetSampleTimingInfoArray(b, entryCount: n, arrayToFill: &i, entriesNeededOut: &n)
        for k in i.indices { i[k].presentationTimeStamp = i[k].presentationTimeStamp - d; if i[k].decodeTimeStamp.isValid { i[k].decodeTimeStamp = i[k].decodeTimeStamp - d } }
        var o: CMSampleBuffer?; CMSampleBufferCreateCopyWithNewTiming(allocator: nil, sampleBuffer: b, sampleTimingEntryCount: n, sampleTimingArray: &i, sampleBufferOut: &o); return o
    }
    func pause() { q.async { if self.held == nil { self.held = Self.now() } } }
    func resume() { q.async { if let h = self.held { self.lost = self.lost + (Self.now() - h); self.held = nil } } }
    func stream(_ s: SCStream, didStopWithError e: Error) { DispatchQueue.main.async { self.broke(e) } }

    /// 停下來並收尾。畫面不動時系統不送新畫面，所以最後補一張，長度才會對
    func finish() async throws -> Double {
        let end = q.sync { self.held ?? Self.now() }
        try? await stream.stopCapture()
        let len: Double = try q.sync {
            over = true; guard begun, let last else { writer.cancelWriting(); throw Oops.empty }
            let t = end - lost, from = lastTime; put(last, at: t); _ = from
            [video, sound, voice].forEach { $0?.markAsFinished() }; writer.endSession(atSourceTime: max(t, lastTime)); return 0
        }
        await writer.finishWriting(); if writer.status != .completed { throw writer.error ?? Oops.empty }
        if sound != nil, voice != nil { try? await Movie.merge(url) }
        return try await AVURLAsset(url: url).load(.duration).seconds + len
    }
    func toss() async { try? await stream.stopCapture(); q.sync { over = true; writer.cancelWriting() } }
}

@MainActor final class Recorder: ObservableObject {
    static let shared = Recorder()
    @Published private(set) var paused = false
    @Published private(set) var clock = "0:00"
    private(set) var running = false
    private var tape: Tape?, hud: Hud?, tick: Timer?, since = Date(), kept = 0.0, rect = CGRect.zero, screen: NSScreen!
    var changed: () -> Void = {}

    func begin(_ r: CGRect, _ s: NSScreen) {
        rect = r; screen = s; Task { await start() }
    }
    private func start() async {
        var mic = Prefs.on("mic")
        if mic, !(await AVCaptureDevice.requestAccess(for: .audio)) { mic = false; Prefs.d.set(false, forKey: "mic"); App.shared.sorry(T("err.mic"), T("err.micSay")) }
        let h = Hud(RecordView(r: self)); h.place(under: rect, on: screen); h.orderFrontRegardless(); hud = h
        try? await Task.sleep(for: .milliseconds(80))   // 等控制列上了畫面，才排除得掉
        do {
            let c = try await Shooter.look(), s = screen.backingScaleFactor
            let t = try Tape(.init(filter: try Shooter.filter(c, screen, hideIcons: Prefs.on("hideIcons")), rect: rect, scale: Prefs.on("half") ? 1 : s, fps: Prefs.on("gif") ? 30 : Prefs.d.integer(forKey: "fps"),
                                   mic: mic && !Prefs.on("gif"), audio: Prefs.on("audio") && !Prefs.on("gif"), cursor: Prefs.on("recCursor"), clicks: Prefs.on("clicks")), to: Item.fresh(T("file.record"), "mp4"))
            t.broke = { [weak self] e in guard let self, self.running else { return }; self.stop() }
            try await t.start(); tape = t; running = true; paused = false; kept = 0; since = Date(); show()
            tick = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in MainActor.assumeIsolated { Recorder.shared.show() } }; changed()
        } catch { close(); App.shared.sorry(T("err.record"), error.localizedDescription) }
    }
    private func show() {
        let n = Int(kept + (paused ? 0 : Date().timeIntervalSince(since))), s = n >= 3600 ? String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60) : String(format: "%d:%02d", n / 60, n % 60)
        if s != clock { clock = s; changed() }
    }
    func toggle() {
        guard running else { return }
        if paused { since = Date(); tape?.resume() } else { kept += Date().timeIntervalSince(since); tape?.pause() }
        paused.toggle(); show(); changed()
    }
    private func close() { tick?.invalidate(); tick = nil; hud?.orderOut(nil); hud = nil; running = false; paused = false; clock = "0:00"; tape = nil; Picker.shared.release(); changed() }
    func stop() {
        guard running, let t = tape else { return }
        let gif = Prefs.on("gif"), s = screen!; close()
        Task {
            do {
                let n = try await t.finish(), i = Item(file: t.url, kind: .video, scale: 1); i.home = s; i.seconds = n; i.thumb = await Movie.cover(t.url)
                if gif {
                    let c = Card(i); Shelf.shared.put(c); c.busy = T("rec.toGif")
                    do { let g = try await Movie.gif(from: t.url); g.home = s; Shelf.shared.shut(c, keep: false); App.shared.deliver(g) } catch { c.busy = nil; App.shared.sorry(T("err.gifKept"), error.localizedDescription) }
                } else { App.shared.deliver(i) }
            } catch { App.shared.sorry(T("err.recorded"), error.localizedDescription) }
        }
    }
    func again() { guard let t = tape else { return }; tick?.invalidate(); running = false; tape = nil; hud?.orderOut(nil); hud = nil; Task { await t.toss(); await start() } }
    func toss() { guard let t = tape else { return }; close(); Task { await t.toss(); try? FileManager.default.removeItem(at: t.url) } }
}

private struct RecordView: View {
    @ObservedObject var r: Recorder
    var body: some View {
        HStack(spacing: 2) {
            Button { r.stop() } label: {
                HStack(spacing: 7) { RoundedRectangle(cornerRadius: 3).fill(.white).frame(width: 11, height: 11); Text(r.clock).font(.system(size: 13, weight: .semibold).monospacedDigit()) }.foregroundStyle(.white)
                    .padding(.horizontal, 13).frame(minWidth: 78).frame(height: 30).background(Capsule().fill(Color.coral)).contentShape(Capsule())
            }.buttonStyle(.plain).help(T("stop")).accessibilityLabel(T("stop")).padding(.trailing, 4)
            small(r.paused ? "play.fill" : "pause.fill", r.paused ? T("rec.resume") : T("rec.pause")) { r.toggle() }
            small("arrow.counterclockwise", T("rec.again")) { r.again() }
            small("trash", T("discard")) { r.toss() }
        }.padding(7).fixedSize()
    }
    private func small(_ s: String, _ n: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: s).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.9)).frame(width: 32, height: 30).contentShape(Rectangle()) }.buttonStyle(.plain).help(n).accessibilityLabel(n) }
}

// MARK: - 影片的後製

enum Movie {
    static func cover(_ u: URL, at t: Double = 0) async -> CGImage? {
        let g = AVAssetImageGenerator(asset: AVURLAsset(url: u)); g.appliesPreferredTrackTransform = true; g.maximumSize = CGSize(width: 480, height: 480)
        guard let i = try? await g.image(at: CMTime(seconds: t, preferredTimescale: 600)).image else { return nil }; return Pic.thumb(i)
    }

    /// 系統聲音和麥克風是兩軌，很多播放器只放第一軌，所以混成一軌；畫面原樣搬過去不重壓
    static func merge(_ u: URL) async throws {
        let a = AVURLAsset(url: u), v = try await a.loadTracks(withMediaType: .video), s = try await a.loadTracks(withMediaType: .audio); guard s.count > 1, let v = v.first else { return }
        let hint = try await v.load(.formatDescriptions).first, r = try AVAssetReader(asset: a), out = u.deletingLastPathComponent().appending(path: "mix.mp4"), w = try AVAssetWriter(outputURL: out, fileType: .mp4)
        let vo = AVAssetReaderTrackOutput(track: v, outputSettings: nil), ao = AVAssetReaderAudioMixOutput(audioTracks: s, audioSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false])
        let vi = AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: hint), ai = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 160000])
        r.add(vo); r.add(ao); w.add(vi); w.add(ai); w.shouldOptimizeForNetworkUse = true
        guard r.startReading(), w.startWriting() else { throw r.error ?? w.error ?? Oops.empty }; w.startSession(atSourceTime: .zero)
        await withTaskGroup(of: Void.self) { g in for (i, o) in [(vi, vo as AVAssetReaderOutput), (ai, ao)] { let p = Pump(i, o); g.addTask { await p.run() } } }
        await w.finishWriting(); guard w.status == .completed, r.status == .completed else { throw w.error ?? r.error ?? Oops.empty }
        _ = try FileManager.default.replaceItemAt(u, withItemAt: out)
    }
    private final class Pump: @unchecked Sendable {
        let i: AVAssetWriterInput, o: AVAssetReaderOutput, q = DispatchQueue(label: "nyanshot.pump"); var done = false
        init(_ i: AVAssetWriterInput, _ o: AVAssetReaderOutput) { self.i = i; self.o = o }
        func run() async { await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in i.requestMediaDataWhenReady(on: q) { [self] in
            while i.isReadyForMoreMediaData, !done { if let b = o.copyNextSampleBuffer(), i.append(b) { continue }; done = true; i.markAsFinished(); c.resume() } } } }
    }

    static func gif(from u: URL) async throws -> Item {
        let a = AVURLAsset(url: u); guard let v = try await a.loadTracks(withMediaType: .video).first else { throw Oops.empty }
        let z = try await v.load(.naturalSize), len = try await a.load(.duration), k = min(1, Double(Prefs.d.integer(forKey: "gifWidth")) / z.width), w = Int(z.width * k), h = Int(z.height * k), to = await Item.fresh(T("file.record"), "gif")
        try await Task.detached(priority: .userInitiated) {
            let r = try AVAssetReader(asset: a), o = AVAssetReaderTrackOutput(track: v, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h])
            o.alwaysCopiesSampleData = false; r.add(o); guard r.startReading() else { throw r.error ?? Oops.empty }
            let g = try GIFEncoder(url: to), rate = 15.0; var hold: (Int, CVPixelBuffer)?
            while let b = o.copyNextSampleBuffer() {   // 一格一格收，每 1/15 秒留最後那張
                guard let p = b.imageBuffer else { continue }; let n = hold == nil ? 0 : Int(b.presentationTimeStamp.seconds * rate)
                if let x = hold, x.0 != n { try autoreleasepool { try g.addFrame(x.1, at: CMTime(value: Int64(x.0) * 20, timescale: 300)) } }; hold = (n, p)
            }
            if r.status == .failed { throw r.error ?? Oops.empty }
            if let x = hold { try g.addFrame(x.1, at: CMTime(value: Int64(x.0) * 20, timescale: 300)); try g.finish(at: max(len, CMTime(value: Int64(x.0) * 20 + 20, timescale: 300))) }
        }.value
        let i = await Item(file: to, kind: .gif); await MainActor.run { i.thumb = nil }; let c = await cover(u); await MainActor.run { i.thumb = c; i.seconds = len.seconds }; return i
    }

    static func cut(_ u: URL, _ r: CMTimeRange) async throws -> URL {
        guard let e = AVAssetExportSession(asset: AVURLAsset(url: u), presetName: AVAssetExportPresetHighestQuality) else { throw Oops.empty }
        let to = await Item.fresh(T("file.record"), "mp4"); e.timeRange = r; e.shouldOptimizeForNetworkUse = true; try await e.export(to: to, as: .mp4); return to
    }
}
