// swift ico.swift → Nyanshot.ico（Windows）。從 icon.png 來，去掉 Mac 圖示外面那圈空白
import AppKit
let from = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: "icon.png")))!.cgImage!.cropping(to: CGRect(x: 96, y: 96, width: 832, height: 832))!
func bare(_ n: Int) -> CGContext {
    let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; let m = CGFloat(n) * 0.005, r = CGRect(x: 0, y: 0, width: n, height: n)
    c.interpolationQuality = .high; c.addPath(CGPath(roundedRect: r.insetBy(dx: m, dy: m), cornerWidth: CGFloat(n) * 0.225, cornerHeight: CGFloat(n) * 0.225, transform: nil)); c.clip(); c.draw(from, in: r); return c
}
func png(_ i: CGImage) -> Data { NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])! }
// 小的用最傳統的點陣格式，256 才用 PNG
func le(_ v: Int, _ n: Int) -> Data { Data((0..<n).map { UInt8(v >> ($0 * 8) & 255) }) }
let sizes = [16, 20, 24, 32, 40, 48, 64, 256]; var head = le(0, 2) + le(1, 2) + le(sizes.count, 2), body = Data()
for n in sizes {
    let c = bare(n); var d = Data()
    if n == 256 { d = png(c.makeImage()!) } else {
        let p = c.data!.assumingMemoryBound(to: UInt8.self), row = (n + 31) / 32 * 4; d = le(40, 4) + le(n, 4) + le(n * 2, 4) + le(1, 2) + le(32, 2) + le(0, 4) + le(n * n * 4 + row * n, 4) + le(0, 16)
        for y in (0..<n).reversed() { for x in 0..<n { let q = p + (y * n + x) * 4, a = Int(q[3]); for i in [2, 1, 0] { d.append(a == 0 ? 0 : UInt8(min(255, (Int(q[i]) * 255 + a / 2) / a))) }; d.append(UInt8(a)) } }
        for y in (0..<n).reversed() { var m = [UInt8](repeating: 0, count: row); for x in 0..<n where p[(y * n + x) * 4 + 3] == 0 { m[x / 8] |= 0x80 >> UInt8(x % 8) }; d.append(contentsOf: m) }
    }
    head += le(n % 256, 1) + le(n % 256, 1) + le(0, 2) + le(1, 2) + le(32, 2) + le(d.count, 4) + le(6 + 16 * sizes.count + body.count, 4); body += d
}
try! (head + body).write(to: URL(fileURLWithPath: "Nyanshot.ico"))
