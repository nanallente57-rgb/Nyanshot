using System;
using System.Collections.Generic;
using System.IO;
using System.Media;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

/// 拍畫面
static class Shot {
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h); [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc); [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc); [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc); [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr o); [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
    [DllImport("gdi32.dll")] static extern bool BitBlt(IntPtr to, int x, int y, int w, int h, IntPtr from, int sx, int sy, uint op); [DllImport("gdi32.dll")] static extern bool StretchBlt(IntPtr to, int x, int y, int w, int h, IntPtr from, int sx, int sy, int sw, int sh, uint op); [DllImport("gdi32.dll")] static extern int SetStretchBltMode(IntPtr dc, int m); [DllImport("gdi32.dll")] static extern bool GdiFlush();
    [StructLayout(LayoutKind.Sequential)] struct Info { public int Size, W, H; public short Planes, Bits; public int Zip, Bytes, X, Y, Used, Need, Mask; } [DllImport("gdi32.dll")] static extern IntPtr CreateDIBSection(IntPtr dc, ref Info i, uint use, out IntPtr bits, IntPtr s, uint o);
    [StructLayout(LayoutKind.Sequential)] struct Cur { public int Size, Flags; public IntPtr H; public Native.P At; } [DllImport("user32.dll")] static extern bool GetCursorInfo(ref Cur c); [StructLayout(LayoutKind.Sequential)] struct IconInfo { public bool Icon; public int X, Y; public IntPtr Mask, Color; } [DllImport("user32.dll")] static extern bool GetIconInfo(IntPtr h, out IconInfo i);
    [DllImport("user32.dll")] static extern bool DrawIconEx(IntPtr dc, int x, int y, IntPtr h, int w, int t, int step, IntPtr b, int f); [DllImport("user32.dll")] static extern IntPtr CopyIcon(IntPtr h); [DllImport("user32.dll")] static extern bool DestroyIcon(IntPtr h); [StructLayout(LayoutKind.Sequential)] struct Bmp { public int T, W, H, Row; public short P, B; public IntPtr D; } [DllImport("gdi32.dll")] static extern int GetObject(IntPtr h, int n, out Bmp b);
    [DllImport("user32.dll")] static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);

    /// 當下的滑鼠長相和位置
    public class Pointer : IDisposable {
        IntPtr h; public Point At; int hx, hy, w, t;
        public static Pointer Now() {
            var c = new Cur { Size = Marshal.SizeOf(typeof(Cur)) }; if (!GetCursorInfo(ref c) || c.Flags != 1 || c.H == IntPtr.Zero) return null; IconInfo i; var h = CopyIcon(c.H); if (h == IntPtr.Zero) return null; if (!GetIconInfo(h, out i)) { DestroyIcon(h); return null; }
            Bmp b; GetObject(i.Color != IntPtr.Zero ? i.Color : i.Mask, Marshal.SizeOf(typeof(Bmp)), out b); if (i.Color != IntPtr.Zero) DeleteObject(i.Color); DeleteObject(i.Mask); return new Pointer { h = h, At = new Point(c.At.X, c.At.Y), hx = i.X, hy = i.Y, w = b.W, t = i.Color != IntPtr.Zero ? b.H : b.H / 2 };
        }
        public void Draw(IntPtr dc, Rect from, double k) { DrawIconEx(dc, (int)Math.Round((At.X - hx - from.X) * k), (int)Math.Round((At.Y - hy - from.Y) * k), h, Math.Max(1, (int)Math.Round(w * k)), Math.Max(1, (int)Math.Round(t * k)), 0, IntPtr.Zero, 3); }
        public void Dispose() { if (h != IntPtr.Zero) { DestroyIcon(h); h = IntPtr.Zero; } }
    }

    /// 一塊可以一直重拍的底片。from 是螢幕上的像素，拍進 W×H
    public sealed class Film : IDisposable {
        IntPtr screen, dc, bmp, old; public readonly IntPtr Bits; public readonly int W, H; public readonly Rect From; readonly double k, size;
        public Film(Rect from, int w = 0, int h = 0) {
            From = from; size = Native.Dpi(new Point(from.X + from.Width / 2, from.Y + from.Height / 2)); W = w > 0 ? w : (int)from.Width; H = h > 0 ? h : (int)from.Height; k = W / from.Width; screen = GetDC(IntPtr.Zero); dc = CreateCompatibleDC(screen); var i = new Info { Size = 40, W = W, H = -H, Planes = 1, Bits = 32 }; bmp = CreateDIBSection(screen, ref i, 0, out Bits, IntPtr.Zero, 0);
            if (bmp == IntPtr.Zero) { Dispose(); throw new OutOfMemoryException(); } old = SelectObject(dc, bmp); SetStretchBltMode(dc, 4);
        }
        public bool Take(Pointer p = null) {
            int x = (int)From.X, y = (int)From.Y; bool ok = W == (int)From.Width && H == (int)From.Height ? BitBlt(dc, 0, 0, W, H, screen, x, y, 0xCC0020) : StretchBlt(dc, 0, 0, W, H, screen, x, y, (int)From.Width, (int)From.Height, 0xCC0020); if (p != null) p.Draw(dc, From, k); GdiFlush(); return ok;
        }
        /// 按下滑鼠時的圈，a 是 1 到 0
        public void Ring(Point p, double a) { using (var g = System.Drawing.Graphics.FromHdc(dc)) using (var b = new System.Drawing.SolidBrush(System.Drawing.Color.FromArgb((int)(a * 70), 255, 122, 89))) using (var e = new System.Drawing.Pen(System.Drawing.Color.FromArgb((int)(a * 230), 255, 122, 89), (float)Math.Max(1.5, 2.5 * size * k))) { g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias; float r = (float)(17 * size * k), x = (float)((p.X - From.X) * k), y = (float)((p.Y - From.Y) * k); g.FillEllipse(b, x - r, y - r, r * 2, r * 2); g.DrawEllipse(e, x - r, y - r, r * 2, r * 2); } }
        public void Add(Pointer p) { p.Draw(dc, From, k); GdiFlush(); }
        /// 請視窗自己畫一次，被別的視窗蓋住的地方也有
        public bool Print(IntPtr h) { bool ok = PrintWindow(h, dc, 2); GdiFlush(); return ok; }
        public BitmapSource Image() { var b = BitmapSource.Create(W, H, 96, 96, PixelFormats.Bgr32, null, Bits, W * H * 4, W * 4); b.Freeze(); return b; }
        public unsafe bool Blank() { int* p = (int*)Bits; long n = (long)W * H; for (long i = 0; i < n; i += 7) if ((p[i] & 0xFFFFFF) != 0) return false; return true; }
        public void Dispose() { if (old != IntPtr.Zero) { SelectObject(dc, old); old = IntPtr.Zero; } if (bmp != IntPtr.Zero) { DeleteObject(bmp); bmp = IntPtr.Zero; } if (dc != IntPtr.Zero) { DeleteDC(dc); dc = IntPtr.Zero; } if (screen != IntPtr.Zero) { ReleaseDC(IntPtr.Zero, screen); screen = IntPtr.Zero; } }
    }

    public static BitmapSource Area(Rect r, bool pointer) { using (var f = new Film(r)) using (var p = pointer ? Pointer.Now() : null) { if (!f.Take(p)) throw new InvalidOperationException(Words.T("err.empty")); return f.Image(); } }
    /// 定住的畫面上補畫滑鼠。r 是這張圖在螢幕上的位置
    public static BitmapSource With(BitmapSource i, Rect r, Pointer p) { using (var f = new Film(r)) { i.CopyPixels(new Int32Rect(0, 0, f.W, f.H), f.Bits, f.W * f.H * 4, f.W * 4); f.Add(p); return f.Image(); } }

    /// 一個視窗。先請它自己畫，拿到全黑的就改拍螢幕上看到的
    public static BitmapSource Window(IntPtr h) {
        if (!Native.IsWindow(h)) throw new InvalidOperationException(Words.T("err.gone")); Rect all = Native.Box(h), see = Rect.Intersect(Native.Inner(h, Native.Seen(h)), all); if (see.IsEmpty || see.Width < 1 || see.Height < 1) throw new InvalidOperationException(Words.T("err.gone")); BitmapSource i;
        using (var f = new Film(all)) i = f.Print(h) && !f.Blank() ? Pic.Crop(f.Image(), new Rect(see.X - all.X, see.Y - all.Y, see.Width, see.Height)) : Area(see, false); double k = Mon.At(new Point(see.X + see.Width / 2, see.Y + see.Height / 2)).K; return Pic.Finish(i, Native.Rounded(h) ? 8 * k : 0, Prefs.On("shadow"), k);
    }

    /// 快門聲：Windows 沒有附，自己做兩下短短的「喀嚓」
    static SoundPlayer shutter;
    public static void Click() { if (!Prefs.On("sound")) return; try { if (shutter == null) { shutter = new SoundPlayer(new MemoryStream(Snap())); shutter.Load(); } shutter.Play(); } catch (Exception) { } }
    static byte[] Snap() {
        const int rate = 44100; int n = rate * 16 / 100; var r = new Random(7); var m = new MemoryStream(); var w = new BinaryWriter(m); w.Write(0x46464952); w.Write(36 + n * 2); w.Write(0x45564157); w.Write(0x20746D66); w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(rate); w.Write(rate * 2); w.Write((short)2); w.Write((short)16); w.Write(0x61746164); w.Write(n * 2); double low = 0;
        for (int i = 0; i < n; i++) { double t = i / (double)rate, v = 0; foreach (var b in new[] { new[] { 0.0, .7, 210 }, new[] { .062, 1, 130 } }) if (t >= b[0]) { double q = t - b[0]; v += b[1] * Math.Exp(-q * b[2]) * Math.Min(1, q * 4000); } low += ((r.NextDouble() * 2 - 1) - low) * .45; w.Write((short)(low * v * 15000)); } return m.ToArray();
    }
}
