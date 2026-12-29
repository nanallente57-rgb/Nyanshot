using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

/// 圖的讀、寫、縮、畫。程式裡的圖一律當成 96 dpi，螢幕的縮放比例只在存檔時寫進去
static class Pic {
    public static BitmapSource Make(int w, int h, PixelFormat f, byte[] d) { var b = BitmapSource.Create(w, h, 96, 96, f, null, d, w * 4); b.Freeze(); return b; }
    public static BitmapSource Draw(int w, int h, Action<DrawingContext> f) { var v = new DrawingVisual(); using (var dc = v.RenderOpen()) f(dc); var b = new RenderTargetBitmap(Math.Max(1, w), Math.Max(1, h), 96, 96, PixelFormats.Pbgra32); b.Render(v); b.Freeze(); return b; }
    public static byte[] Bytes(BitmapSource i, Int32Rect r) { var d = new byte[r.Width * r.Height * 4]; Four(i).CopyPixels(r, d, r.Width * 4, 0); return d; }
    /// 每點四個位元組的格式
    public static BitmapSource Four(BitmapSource i) { if (i.Format == PixelFormats.Bgr32 || i.Format == PixelFormats.Pbgra32) return i; var c = new FormatConvertedBitmap(i, i.Format == PixelFormats.Bgr24 ? PixelFormats.Bgr32 : PixelFormats.Pbgra32, null, 0); c.Freeze(); return c; }
    public static BitmapSource Crop(BitmapSource i, Rect r) {
        var q = Rect.Intersect(new Rect(Math.Round(r.X), Math.Round(r.Y), Math.Round(r.Width), Math.Round(r.Height)), new Rect(0, 0, i.PixelWidth, i.PixelHeight)); if (q.IsEmpty || q.Width < 1 || q.Height < 1) return i; var p = new Int32Rect((int)q.X, (int)q.Y, (int)q.Width, (int)q.Height);
        i = Four(i); return Make(p.Width, p.Height, i.Format, Bytes(i, p));   // 複製一份，不然會一直抓著整張大圖
    }
    static BitmapEncoder Encoder(BitmapSource i, double k, bool jpeg) {
        BitmapEncoder e = jpeg ? new JpegBitmapEncoder { QualityLevel = 90 } : (BitmapEncoder)new PngBitmapEncoder(); if (jpeg && i.Format != PixelFormats.Bgr32) i = Flat(i); if (i.Format == PixelFormats.Bgr32) i = new FormatConvertedBitmap(i, PixelFormats.Bgr24, null, 0);
        int row = (i.PixelWidth * i.Format.BitsPerPixel + 31) / 32 * 4; if (k != 1 && (long)row * i.PixelHeight < int.MaxValue) { var d = new byte[row * i.PixelHeight]; i.CopyPixels(d, row, 0); i = BitmapSource.Create(i.PixelWidth, i.PixelHeight, 96 * k, 96 * k, i.Format, null, d, row); } e.Frames.Add(BitmapFrame.Create(i)); return e;
    }
    public static byte[] Png(BitmapSource i, double k) { using (var m = new MemoryStream()) { Encoder(i, k, false).Save(m); return m.ToArray(); } }
    public static void Write(BitmapSource i, double k, string to) { using (var s = File.Create(to)) Encoder(i, k, Path.GetExtension(to).ToLowerInvariant() == ".jpg").Save(s); }
    /// 透明的地方墊白
    public static BitmapSource Flat(BitmapSource i) { i = Four(i); if (i.Format == PixelFormats.Bgr32) return i; int w = i.PixelWidth, h = i.PixelHeight; var d = Bytes(i, new Int32Rect(0, 0, w, h)); for (int n = 0; n < d.Length; n += 4) { int a = 255 - d[n + 3]; if (a == 0) continue; d[n] = (byte)Math.Min(255, d[n] + a); d[n + 1] = (byte)Math.Min(255, d[n + 1] + a); d[n + 2] = (byte)Math.Min(255, d[n + 2] + a); d[n + 3] = 255; } return Make(w, h, PixelFormats.Bgr32, d); }
    public static BitmapSource Read(string f) { try { using (var s = File.OpenRead(f)) return Read(s); } catch (Exception e) when (e is IOException || e is NotSupportedException || e is FileFormatException || e is UnauthorizedAccessException || e is ArgumentException || e is System.Runtime.InteropServices.COMException || e is OverflowException) { return null; } }
    public static BitmapSource Read(Stream s) {
        var f = BitmapDecoder.Create(s, BitmapCreateOptions.PreservePixelFormat | BitmapCreateOptions.IgnoreColorProfile, BitmapCacheOption.OnLoad).Frames[0]; BitmapSource i = f; int turn = 0; try { var m = f.Metadata as BitmapMetadata; object o = m == null ? null : m.GetQuery("System.Photo.Orientation"); int n = o == null ? 1 : Convert.ToInt32(o); turn = n == 3 ? 180 : n == 6 ? 90 : n == 8 ? 270 : 0; } catch (Exception) { }
        if (turn != 0) i = new TransformedBitmap(i, new RotateTransform(turn)); i = Four(i); int w = i.PixelWidth, h = i.PixelHeight; return Make(w, h, i.Format, Bytes(i, new Int32Rect(0, 0, w, h)));
    }
    /// 縮小的一張；很長的長截圖只取最上面那段
    public static BitmapSource Thumb(BitmapSource i, double width = 480) { double w = i.PixelWidth, h = Math.Min(i.PixelHeight, w * 2.4), k = Math.Min(1, width / w); var part = h < i.PixelHeight ? Crop(i, new Rect(0, 0, w, h)) : i; return Shrink(part, Math.Max(1, (int)(w * k)), Math.Max(1, (int)(h * k))); }
    public static BitmapSource Shrink(BitmapSource i, int w, int h) { if (w == i.PixelWidth && h == i.PixelHeight) return i; return Draw(w, h, dc => { var g = new DrawingGroup(); RenderOptions.SetBitmapScalingMode(g, BitmapScalingMode.HighQuality); using (var c = g.Open()) Put(c, i, new Rect(0, 0, w, h)); dc.DrawDrawing(g); }); }
    /// 顯示卡放不下太長的圖，切成幾段畫
    const int Most = 4096;
    public static void Put(DrawingContext dc, BitmapSource i, Rect r) {
        if (i.PixelHeight <= Most && i.PixelWidth <= Most) { dc.DrawImage(i, r); return; } double kx = r.Width / i.PixelWidth, ky = r.Height / i.PixelHeight;
        for (int y = 0; y < i.PixelHeight; y += Most) for (int x = 0; x < i.PixelWidth; x += Most) { var p = new Int32Rect(x, y, Math.Min(Most, i.PixelWidth - x), Math.Min(Most, i.PixelHeight - y)); dc.DrawImage(Tile(i, p), new Rect(r.X + p.X * kx, r.Y + p.Y * ky, p.Width * kx, p.Height * ky)); }
    }
    static readonly System.Runtime.CompilerServices.ConditionalWeakTable<BitmapSource, Dictionary<Int32Rect, BitmapSource>> tiles = new System.Runtime.CompilerServices.ConditionalWeakTable<BitmapSource, Dictionary<Int32Rect, BitmapSource>>();
    static BitmapSource Tile(BitmapSource i, Int32Rect p) { var d = tiles.GetValue(i, _ => new Dictionary<Int32Rect, BitmapSource>()); BitmapSource b; if (!d.TryGetValue(p, out b)) { b = new CroppedBitmap(i, p); b.Freeze(); d[p] = b; } return b; }
    /// 四角切圓；shadow＝外面加一圈影子
    public static BitmapSource Finish(BitmapSource i, double round, bool shadow, double k) {
        double w = i.PixelWidth, h = i.PixelHeight, m = shadow ? Math.Round(48 * k) : 0; if (round <= 0 && !shadow) return i; var at = new Rect(m, Math.Max(0, m - Math.Round(4 * k)), w, h); var all = new ContainerVisual();
        if (shadow) { var s = new DrawingVisual { Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 40 * k, ShadowDepth = 12 * k, Direction = 270, Opacity = .5, Color = Colors.Black, RenderingBias = System.Windows.Media.Effects.RenderingBias.Quality } }; using (var dc = s.RenderOpen()) dc.DrawRoundedRectangle(Brushes.Black, null, new Rect(at.X + 1, at.Y + 1, w - 2, h - 2), round, round); all.Children.Add(s); }
        var v = new DrawingVisual(); using (var dc = v.RenderOpen()) { if (round > 0) dc.PushClip(new RectangleGeometry(at, round, round)); dc.DrawImage(i, at); if (round > 0) dc.Pop(); } all.Children.Add(v);
        var b = new RenderTargetBitmap((int)(w + m * 2), (int)(h + m * 2), 96, 96, PixelFormats.Pbgra32); b.Render(all); b.Freeze(); return b;
    }
}
