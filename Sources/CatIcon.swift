import AppKit
import SwiftUI

/// 選單列那隻貓：貓形貼紙、右下翹角、眨一下眼。格子是 36×36，左上角起算。
enum CatIcon {
    static func outline() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 33, y: 21)); p.addLine(to: CGPoint(x: 33, y: 7.2))
        p.addCurve(to: CGPoint(x: 28.2, y: 5), control1: CGPoint(x: 33, y: 4.3), control2: CGPoint(x: 30.2, y: 3.3)); p.addLine(to: CGPoint(x: 24.3, y: 8.4)); p.addLine(to: CGPoint(x: 11.7, y: 8.4)); p.addLine(to: CGPoint(x: 7.8, y: 5))
        p.addCurve(to: CGPoint(x: 3, y: 7.2), control1: CGPoint(x: 5.8, y: 3.3), control2: CGPoint(x: 3, y: 4.3)); p.addLine(to: CGPoint(x: 3, y: 25.5))
        p.addArc(tangent1End: CGPoint(x: 3, y: 32.5), tangent2End: CGPoint(x: 10, y: 32.5), radius: 7); p.addLine(to: CGPoint(x: 21.5, y: 32.5)); return p
    }
    static func peel() -> CGPath {
        let p = CGMutablePath(); p.move(to: CGPoint(x: 33, y: 21)); p.addLine(to: CGPoint(x: 21.5, y: 32.5)); p.addLine(to: CGPoint(x: 21.5, y: 27))
        p.addArc(tangent1End: CGPoint(x: 21.5, y: 21), tangent2End: CGPoint(x: 27.5, y: 21), radius: 6); p.closeSubpath(); return p
    }
    static func wink(_ x: CGFloat = 0) -> CGPath { let p = CGMutablePath(); p.move(to: CGPoint(x: 18.6 + x, y: 18.8)); p.addCurve(to: CGPoint(x: 23.6 + x, y: 18.8), control1: CGPoint(x: 19.6 + x, y: 16.9), control2: CGPoint(x: 22.6 + x, y: 16.9)); return p }

    enum Mood { case usual, recording, paused }
    /// 平常是單色，跟著選單列變黑白；錄影時整隻變紅，看一眼就知道還在錄
    static func menu(_ m: Mood, colour: Bool) -> NSImage {
        let i = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.scaleBy(x: 0.5, y: 0.5); c.setLineCap(.round); c.setLineJoin(.round)
            let line: CGColor, face: CGColor?
            switch m { case .usual: line = colour ? NSColor.coral.cgColor : .black; face = colour ? CGColor(srgbRed: 1, green: 0.965, blue: 0.918, alpha: 1) : nil
            case .recording: line = CGColor(srgbRed: 1, green: 0.27, blue: 0.23, alpha: 1); face = nil; case .paused: line = CGColor(srgbRed: 1, green: 0.62, blue: 0.1, alpha: 1); face = nil }
            if let face { let f = CGMutablePath(); f.addPath(outline()); f.addLine(to: CGPoint(x: 33, y: 21)); c.setFillColor(face); c.addPath(f); c.fillPath() }
            c.setStrokeColor(line); c.setFillColor(line); c.setLineWidth(3); c.addPath(outline()); c.strokePath()
            c.setLineWidth(2.4); c.addPath(peel()); c.drawPath(using: .fillStroke)
            let eye = face == nil ? line : CGColor(srgbRed: 0.17, green: 0.2, blue: 0.31, alpha: 1); c.setFillColor(eye); c.setStrokeColor(eye)
            c.fillEllipse(in: CGRect(x: 9.1, y: 15.5, width: 5, height: 5)); c.setLineWidth(2.3); c.addPath(wink()); c.strokePath(); return true
        }
        i.isTemplate = m == .usual && !colour; i.accessibilityDescription = "Nyanshot"; return i
    }

    struct Head: Shape { func path(in r: CGRect) -> SwiftUI.Path {   // 倒數用的實心貓頭，和縮圖卡片一樣圓
        let e = r.height * 0.13, b = CGRect(x: r.minX, y: 0, width: r.width, height: r.height - e)
        return SwiftUI.Path(Note.sticker(b, ear: e, soft: 0.8)).applying(CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: r.maxY)) } }
    struct Wink: Shape { func path(in r: CGRect) -> SwiftUI.Path { let k = min(r.width, r.height) / 36; return SwiftUI.Path(CatIcon.wink()).applying(CGAffineTransform(scaleX: k, y: k)) } }
}

/// 倒數：貓頭上有數字，最後眨一下眼就拍
struct Countdown: View {
    @ObservedObject var t: Timing
    var body: some View {
        ZStack {
            CatIcon.Head().fill(Color.coral).overlay(CatIcon.Head().stroke(.white, lineWidth: 5)).frame(width: 112, height: 104)
            if t.left > 0 { Text("\(t.left)").font(.system(size: 46, weight: .bold, design: .rounded)).foregroundStyle(.white).offset(y: 7).contentTransition(.numericText(countsDown: true)) }
            else { ZStack { Circle().fill(.white).frame(width: 15, height: 15).offset(x: -18.5, y: 1); CatIcon.Wink().stroke(.white, style: .init(lineWidth: 7, lineCap: .round)).frame(width: 104, height: 104) } }
        }.frame(width: 130, height: 130).animation(.snappy(duration: 0.2), value: t.left)
    }
}
@MainActor final class Timing: ObservableObject {
    static let shared = Timing()
    @Published var left = 0
    private var panel: Ghost?, job: Task<Void, Never>?
    func run(_ n: Int, over r: CGRect, on s: NSScreen, then f: @escaping () -> Void) {
        stop(); left = n; let p = Ghost(s.global(CGRect(x: r.midX - 65, y: r.midY - 65, width: 130, height: 130)), level: NSWindow.Level(NSWindow.Level.screenSaver.rawValue + 1))
        p.contentView = NSHostingView(rootView: Countdown(t: self)); p.ignoresMouseEvents = true; p.orderFrontRegardless(); panel = p
        job = Task { while left > 0 { try? await Task.sleep(for: .seconds(1)); if Task.isCancelled { return }; left -= 1 }
            try? await Task.sleep(for: .milliseconds(250)); if Task.isCancelled { return }; panel?.orderOut(nil); panel = nil; job = nil; f() }
    }
    var running: Bool { job != nil }
    func stop() { job?.cancel(); job = nil; panel?.orderOut(nil); panel = nil }
}
