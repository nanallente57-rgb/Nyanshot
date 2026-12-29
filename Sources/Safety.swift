import AppKit

/// 選取畫面開著時，偶爾有一下點擊沒有送到。實際用的時候遇過，那個位置最上面就是 Nyanshot 自己，原因還不清楚。
/// 系統數得到滑鼠按過幾次（不用任何權限）；數到了、我們卻沒收到，就把那一下補回來。只在選取畫面開著的時候看。
@MainActor final class Safety {
    static let shared = Safety()
    private(set) var heard = 0
    /// 選取畫面收到一下。補過之後才來的是同一下，不另外算
    func got(_ e: NSEvent) {
        if let t = patched, e.timestamp > 0, e.timestamp <= t { patched = nil } else { heard += 1 }
    }
    private var patched: Double?
    /// 測試時可以換掉
    var presses: () -> UInt32 = { CGEventSource.counterForEventType(.combinedSessionState, eventType: .leftMouseDown) }
    var pressed: () -> Bool = { CGEventSource.buttonState(.combinedSessionState, button: .left) }
    var mouse: () -> NSPoint = { NSEvent.mouseLocation }
    private var timer: Timer?, base: UInt32 = 0, seen: (at: NSPoint, time: Double)?
    private var lost: (NSPoint) -> Void = { _ in }, track: ((NSPoint, Bool) -> Void)?

    func begin(_ f: @escaping (NSPoint) -> Void) {
        end(); heard = 0; patched = nil; base = presses(); lost = f
        let t = Timer(timeInterval: 1 / 120, repeats: true) { _ in MainActor.assumeIsolated { Safety.shared.look() } }; RunLoop.main.add(t, forMode: .common); timer = t
    }
    func end() {
        timer?.invalidate(); timer = nil; seen = nil; track = nil
    }
    func follow(_ f: @escaping (NSPoint, Bool) -> Void) { track = f }

    private func look() {
        if let track { let d = pressed(); if !d { self.track = nil }; track(mouse(), d); return }
        let n = Int(presses() &- base); guard n > heard else { seen = nil; return }
        guard let s = seen else { seen = (mouse(), CACurrentMediaTime()); return }
        guard CACurrentMediaTime() - s.time > 0.06 else { return }   // 可能只是還在路上
        seen = nil; heard = n; patched = CACurrentMediaTime(); lost(s.at)
    }
}
