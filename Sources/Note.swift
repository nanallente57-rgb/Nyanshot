import AppKit

/// 便利貼貓：左上角探出一顆貓頭，右邊寫尺寸或時間，下面是截圖
enum Note {
    /// 貓頭多大（1＝原始大小）；耳朵和上面那條白邊跟著它縮放
    #if SELFTEST
    static let k = CGFloat(Double(ProcessInfo.processInfo.environment["CAT"] ?? "") ?? 0.52)
    #else
    static let k: CGFloat = 0.52
    #endif
    static let ear = (28 * k).rounded(.up), strip = (34 * k).rounded(), edge: CGFloat = 5, round: CGFloat = 16
    static let ink = CGColor(srgbRed: 0.24, green: 0.25, blue: 0.33, alpha: 1), blush = CGColor(srgbRed: 1, green: 0.72, blue: 0.66, alpha: 1)

    /// 幾種貓：紙就是牠的毛色
    enum Cat: Int, CaseIterable {
        case white, orange, calico, grey, black, siamese
        private static func c(_ h: Int) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
        var paper: CGColor { Self.c([0xFFFEFB, 0xFFD9A8, 0xFFFBF3, 0xD3D9E2, 0x3E4049, 0xF7EBDB][rawValue]) }
        var inner: CGColor { Self.c([0xFFB8A8, 0xFFB39A, 0xFFB8A8, 0xF3B9BC, 0x8C6A72, 0xC79A8C][rawValue]) }   // 耳朵裡面
        var mark: CGColor { Self.c([0, 0xF2A355, 0xF2A65E, 0x9FA9B8, 0, 0x7A5A4C][rawValue]) }
        var ink: CGColor { self == .black ? Self.c(0xF6E7B4) : Note.ink }
        var collar: CGColor { Self.c([0xFF7A59, 0x4FA3A0, 0x5B8DD9, 0xE8798F, 0xFF7A59, 0x5B8DD9][rawValue]) }
        /// 輪流換；設定裡關掉就一律白貓
        @MainActor static func next() -> Cat { guard Prefs.on("cats") else { return .white }; let n = Prefs.d.integer(forKey: "cat"); Prefs.d.set((n + 1) % allCases.count, forKey: "cat"); return Cat(rawValue: n) ?? .white }
        var after: Cat { Cat(rawValue: (rawValue + 1) % Self.allCases.count)! }
        var words: CGColor { self == .black ? CGColor(gray: 1, alpha: 0.72) : CGColor(gray: self == .white ? 0.48 : 0.36, alpha: 1) }
    }

    /// 頂點加圓角半徑，圍成一圈
    static func loop(_ q: [(x: CGFloat, y: CGFloat, r: CGFloat)]) -> CGPath {
        let p = CGMutablePath(), n = q.count; p.move(to: CGPoint(x: (q[n - 1].x + q[0].x) / 2, y: (q[n - 1].y + q[0].y) / 2))
        for i in 0..<n { let a = q[i], b = q[(i + 1) % n]; p.addArc(tangent1End: CGPoint(x: a.x, y: a.y), tangent2End: CGPoint(x: b.x, y: b.y), radius: a.r) }
        p.closeSubpath(); return p
    }
    static func outline(_ w: CGFloat, _ t: CGFloat) -> CGPath {
        loop([(0, t - 8 * k, 30 * k), (10 * k, t + 29 * k, 6.5 * k), (36 * k, t + 7 * k, 7 * k), (54 * k, t + 7 * k, 7 * k), (80 * k, t + 29 * k, 6.5 * k), (90 * k, t, 9 * k), (w, t, round), (w, 0, round), (0, 0, round)])
    }
    /// 收起來時只剩的一顆頭（原始大小，上緣在 0，鈴鐺掛在下巴外面）；headBox 是整顆含鈴鐺的範圍
    static let head = loop([(-2, -14, 24), (10, 29, 6.5), (36, 7, 7), (54, 7, 7), (80, 29, 6.5), (92, -14, 24), (80, -39, 24), (10, -39, 24)]), headBox = CGRect(x: -3, y: -46, width: 96, height: 74)

    /// 紙的上緣在 top；回傳整張臉，右眼另外給，好讓牠眨眼。裡面照原始大小畫，最後一起縮
    static func face(_ top: CGFloat, _ cat: Cat = .white) -> (CALayer, eye: CAShapeLayer) {
        let all = CALayer(), m: CGFloat = 45, t: CGFloat = 0, y = t - 12, strip: CGFloat = 34
        all.anchorPoint = .zero; all.position = CGPoint(x: 0, y: top); all.setAffineTransform(CGAffineTransform(scaleX: k, y: k))
        func add(_ p: CGPath, fill: CGColor? = nil, line: CGColor? = nil, _ w: CGFloat = 1.4) -> CAShapeLayer {
            let l = CAShapeLayer(); l.path = p; l.fillColor = fill; l.strokeColor = line; l.lineWidth = w; l.lineCap = .round; l.lineJoin = .round; all.addSublayer(l); return l
        }
        let ink = cat.ink
        // 花紋只長在貓頭的範圍裡
        let coat = CALayer(), clip = CAShapeLayer(); clip.path = loop([(0, t - 8, 30), (10, t + 29, 6.5), (36, t + 7, 7), (54, t + 7, 7), (80, t + 29, 6.5), (90, t, 9), (90, t - 34, 0.1), (0, t - 34, 0.1)]); coat.mask = clip; all.addSublayer(coat)
        func spot(_ p: CGPath, _ c: CGColor) { let l = CAShapeLayer(); l.path = p; l.fillColor = c; coat.addSublayer(l) }
        func stripe(_ a: CGPoint, _ b: CGPoint, _ w: CGFloat = 3.4) { let l = CAShapeLayer(), p = CGMutablePath(); p.move(to: a); p.addLine(to: b); l.path = p; l.strokeColor = cat.mark; l.lineWidth = w; l.lineCap = .round; coat.addSublayer(l) }
        switch cat {
        case .orange, .grey:
            stripe(CGPoint(x: m, y: t + 6), CGPoint(x: m, y: t - 1)); for s in [CGFloat(-1), 1] { stripe(CGPoint(x: m + s * 7.5, y: t + 6), CGPoint(x: m + s * 7, y: t + 0.5)) }
        case .calico:
            spot(CGPath(ellipseIn: CGRect(x: -6, y: t - 9, width: 40, height: 44), transform: nil), cat.mark); spot(CGPath(ellipseIn: CGRect(x: 58, y: t - 1, width: 40, height: 40), transform: nil), CGColor(srgbRed: 0.33, green: 0.32, blue: 0.36, alpha: 1))
        case .siamese:
            for s in [CGFloat(-1), 1] { spot(CGPath(ellipseIn: CGRect(x: m + s * 35 - 15, y: t + 3, width: 30, height: 40), transform: nil), cat.mark) }
            spot(CGPath(ellipseIn: CGRect(x: m - 12, y: y - 14, width: 24, height: 19), transform: nil), cat.mark.copy(alpha: 0.32)!)
        default: break
        }
        for s in [CGFloat(-1), 1] { _ = add(loop([(m + s * 29.5, t + 18, 2.5), (m + s * 32.5, t + 4, 2.5), (m + s * 18, t + 8.5, 2.5)]), fill: cat.inner) }
        _ = add(dot(m - 15, y, 3), fill: ink); let eye = add(dot(m + 15, y, 3), fill: ink, line: ink, 0)
        _ = add(CGPath(ellipseIn: CGRect(x: m - 1.8, y: y - 4.2, width: 3.6, height: 2.6), transform: nil), fill: ink)
        let lines = CGMutablePath()
        for s in [CGFloat(-1), 1] {
            lines.move(to: CGPoint(x: m, y: y - 4)); lines.addCurve(to: CGPoint(x: m + s * 6, y: y - 6), control1: CGPoint(x: m, y: y - 10), control2: CGPoint(x: m + s * 6, y: y - 10))
            for (d, tilt) in [(CGFloat(4), CGFloat(1.2)), (8, -1.2)] { lines.move(to: CGPoint(x: m + s * 25, y: y - d)); lines.addLine(to: CGPoint(x: m + s * 33.5, y: y - d + tilt)) }
        }
        _ = add(lines, line: ink)
        let neck = t - strip + 1, collar = CGMutablePath(); collar.move(to: CGPoint(x: m - 19, y: neck)); collar.addLine(to: CGPoint(x: m + 19, y: neck)); _ = add(collar, line: cat.collar, 3)
        let b = CGRect(x: m - 5.5, y: neck - 10.5, width: 11, height: 11), seam = CGMutablePath(); seam.move(to: CGPoint(x: b.minX + 1, y: b.midY + 0.8)); seam.addLine(to: CGPoint(x: b.maxX - 1, y: b.midY + 0.8))
        _ = add(CGPath(ellipseIn: b, transform: nil), fill: CGColor(srgbRed: 1, green: 0.8, blue: 0.32, alpha: 1), line: Note.ink, 1.1); _ = add(seam, line: Note.ink, 1.1); _ = add(dot(m, b.minY + 3.2, 1.2), fill: Note.ink)
        return (all, eye)
    }
    static func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil) }
    static func wink(_ e: CAShapeLayer, _ on: Bool) {
        CATransaction.begin(); CATransaction.setDisableActions(true); let y: CGFloat = -12
        if on { let p = CGMutablePath(); p.move(to: CGPoint(x: 56, y: y - 1)); p.addCurve(to: CGPoint(x: 64, y: y - 1), control1: CGPoint(x: 57.5, y: y + 3), control2: CGPoint(x: 62.5, y: y + 3)); e.path = p; e.fillColor = nil; e.lineWidth = 1.8 }
        else { e.path = dot(60, y, 3); e.fillColor = e.strokeColor; e.lineWidth = 0 }
        CATransaction.commit()
    }

    /// 倒數用的實心貓頭：耳尖、兩耳之間、臉頰、下巴都是大圓弧；ear＝耳朵露出來的高度，圓過之後剛好這麼高
    static func sticker(_ b: CGRect, ear e: CGFloat, soft k: CGFloat = 1) -> CGPath {
        func head(_ e: CGFloat) -> CGPath {
            let p = CGMutablePath(), t = b.maxY, low = CGPoint(x: b.midX, y: b.minY)
            func half(_ s: CGFloat) -> [(CGPoint, CGFloat)] {
                let x = b.midX + s * b.width / 2
                return [(CGPoint(x: x, y: b.minY), 30 * k), (CGPoint(x: x, y: t - 22 * k), 40 * k), (CGPoint(x: x - s * 10 * k, y: t + e), 12 * k), (CGPoint(x: x - s * min(62 * k, b.width * 0.36), y: t), min(30 * k, b.width * 0.12))]
            }
            let q = half(1) + half(-1).reversed(); p.move(to: low)
            for i in q.indices { p.addArc(tangent1End: q[i].0, tangent2End: i + 1 < q.count ? q[i + 1].0 : low, radius: q[i].1) }
            p.closeSubpath(); return p
        }
        var lo = e, hi = e * 4
        for _ in 0..<20 { let m = (lo + hi) / 2; if head(m).boundingBoxOfPath.maxY > b.maxY + e { hi = m } else { lo = m } }
        return head(lo)
    }
}
