using System;
using static Words;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

enum Tool { pick, crop, box, oval, arrow, line, text, mosaic, number, pen, marker }

/// 一個標註。座標是圖上的點（左上角起算，1 點＝截圖時螢幕縮放前的 1 點）。改的時候一律先複製，復原才不會跟著變
class Mark {
    public Guid Id = Guid.NewGuid(); public Tool Tool; public List<Point> Pts; public Color Color; public int Size, Number = 1; public bool Fill; public string Text = "";
    public Mark(Tool t, Color c, int s, bool f, params Point[] p) { Tool = t; Pts = p.ToList(); Color = c; Size = s; Fill = f; }
    public Mark With(Action<Mark> f) { var m = (Mark)MemberwiseClone(); m.Pts = Pts.ToList(); f(m); return m; }
    public bool Same(Mark o) { return Id == o.Id && Color == o.Color && Size == o.Size && Fill == o.Fill && Text == o.Text && Pts.SequenceEqual(o.Pts); }

    /// 和 CleanShot 的標註視窗一樣；F＝實心方框
    public static readonly string Keys = "VKREALTPCDM"; public static string Key(Tool t) { return Keys[(int)t] + ""; } public static bool Fills(Tool t) { return t == Tool.box || t == Tool.oval || t == Tool.text; }
    static Color C(double r, double g, double b) { return Color.FromRgb((byte)Math.Round(r * 255), (byte)Math.Round(g * 255), (byte)Math.Round(b * 255)); }
    public static readonly Color[] Colors = { C(.957, .099, .202), C(1, .58, .1), C(1, .82, .1), C(.18, .75, .36), C(.1, .5, .98), C(.08, .08, .08), C(1, 1, 1) };
    public double Line { get { return new[] { 1.5, 2.5, 4, 6, 9 }[Size]; } } public double Letter { get { return new[] { 13.0, 17, 22, 30, 42 }[Size]; } } double Dot { get { return new[] { 9.0, 11, 14, 18, 24 }[Size]; } } double Wide { get { return Tool == Tool.marker ? Line * 3 + 8 : Line; } }
    Brush Ink { get { return .299 * Color.R + .587 * Color.G + .114 * Color.B > 170 ? Shape.Grey(.1, 1) : Brushes.White; } }
    static FormattedText Words_(string s, double size, FontWeight w, Brush b) { return new FormattedText(s, CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, new Typeface(global::Words.Font, FontStyles.Normal, w, FontStretches.Normal), size, b, 1); }
    FormattedText Words { get { return Words_(Text, Letter, FontWeights.SemiBold, Fill ? Ink : Shape.Fill(Color)); } } public Brush TextInk { get { return Fill ? Ink : Shape.Fill(Color); } }

    public Rect Rect { get { var a = Pts[0]; if (Tool == Tool.text) { var t = Words; return new Rect(a.X, a.Y, Math.Max(t.WidthIncludingTrailingWhitespace, 8) + 12, Math.Max(t.Height, Letter) + 6); } if (Tool == Tool.number) return new Rect(a.X - Dot, a.Y - Dot, Dot * 2, Dot * 2); var r = new Rect(a, a); foreach (var p in Pts) r.Union(p); return r; } }
    Geometry Path() {
        var r = Rect; if (Tool == Tool.box) return new RectangleGeometry(r, Math.Min(4, r.Width / 2), Math.Min(4, r.Height / 2)); if (Tool == Tool.oval) return new EllipseGeometry(r); if (Tool == Tool.line) return new LineGeometry(Pts[0], Pts[1]); var g = new StreamGeometry { FillRule = FillRule.Nonzero };
        using (var c = g.Open()) {
            if (Tool == Tool.arrow) {   // 尾巴細、往前慢慢變粗的箭頭
                Point a = Pts[0], b = Pts[1]; double n = Math.Max((b - a).Length, 1), hd = Math.Min(Line * 4.6 + 6, n * .9), w = hd * .52, neck = Line * .95, tail = Line * .35, back = hd * .82; var u = (b - a) / n; var v = new Vector(-u.Y, u.X); Func<double, double, Point> at = (d, s) => b - u * d + v * s;
                c.BeginFigure(at(n, tail), true, true); c.PolyLineTo(new[] { at(back, neck), at(hd, w), b, at(hd, -w), at(back, -neck), at(n, -tail) }, true, true);
            } else if (Tool == Tool.pen || Tool == Tool.marker) {
                c.BeginFigure(Pts[0], false, false); if (Pts.Count < 3) c.LineTo(Pts.Last() == Pts[0] ? Pts[0] + new Vector(.1, 0) : Pts.Last(), true, true); else { for (int i = 1; i < Pts.Count - 1; i++) c.QuadraticBezierTo(Pts[i], new Point((Pts[i].X + Pts[i + 1].X) / 2, (Pts[i].Y + Pts[i + 1].Y) / 2), true, true); c.LineTo(Pts.Last(), true, true); }
            } else { c.BeginFigure(r.TopLeft, true, true); c.PolyLineTo(new[] { r.TopRight, r.BottomRight, r.BottomLeft }, true, true); }
        } return g;
    }
    /// 馬賽克和螢光筆要看底圖，由 patch 給：一塊圖和它的位置
    public void Draw(DrawingContext dc, Func<Mark, Patch> patch) {
        var ink = Shape.Fill(Color); if (Tool == Tool.box || Tool == Tool.oval) dc.DrawGeometry(Fill ? ink : null, Fill ? null : Shape.Line(ink, Line), Path()); else if (Tool == Tool.line || Tool == Tool.pen) dc.DrawGeometry(null, Shape.Line(ink, Line), Path()); else if (Tool == Tool.arrow) dc.DrawGeometry(ink, Shape.Line(ink, Line * .5), Path());
        else if (Tool == Tool.mosaic || Tool == Tool.marker) { var p = patch(this); if (p == null) return; var g = new DrawingGroup(); RenderOptions.SetBitmapScalingMode(g, Tool == Tool.mosaic ? BitmapScalingMode.NearestNeighbor : BitmapScalingMode.HighQuality); using (var c = g.Open()) c.DrawImage(p.Image, p.At); dc.DrawDrawing(g); }
        else if (Tool == Tool.number) { var r = Rect; for (int i = 3; i > 0; i--) dc.DrawEllipse(Shape.Grey(0, .09), null, Pts[0], Dot + i * .7, Dot + i * .7); dc.DrawEllipse(ink, null, Pts[0], Dot, Dot); var t = Words_(Number + "", Dot * (Number > 9 ? .98 : 1.18), FontWeights.Bold, Ink); dc.DrawText(t, new Point(Pts[0].X - t.Width / 2, Pts[0].Y - t.Height / 2)); }
        else if (Tool == Tool.text) { var r = Rect; if (Fill) dc.DrawRoundedRectangle(ink, null, r, 6, 6); dc.DrawText(Words, new Point(r.X + 6, r.Y + 3)); }
    }
    public bool Hit(Point p, double slack) {
        if (Tool == Tool.text || Tool == Tool.number || Tool == Tool.mosaic) { var r = Rect; r.Inflate(slack / 2, slack / 2); return r.Contains(p); } var g = Path(); if ((Tool == Tool.arrow || Fill && Tool != Tool.pen && Tool != Tool.marker && Tool != Tool.line) && g.FillContains(p)) return true; return g.StrokeContains(new Pen(Brushes.Black, (Tool == Tool.arrow ? 0 : Wide) + slack * 2), p);
    }
    public void Shift(Vector d) { Pts = Pts.Select(p => p + d).ToList(); }
    public Point[] Knobs { get { return Tool == Tool.line || Tool == Tool.arrow ? Pts.ToArray() : Tool == Tool.box || Tool == Tool.oval || Tool == Tool.mosaic ? Corners(Rect) : new Point[0]; } }
    /// 左上起順時針
    public static Point[] Corners(Rect r) { double x = r.X + r.Width / 2, y = r.Y + r.Height / 2; return new[] { r.TopLeft, new Point(x, r.Top), r.TopRight, new Point(r.Right, y), r.BottomRight, new Point(x, r.Bottom), r.BottomLeft, new Point(r.Left, y) }; }
    public void Drag(int i, Point p, Rect r) { if (Tool == Tool.line || Tool == Tool.arrow) Pts[i] = p; else { var q = VeilView.Stretch(r, i, p); Pts = new List<Point> { q.TopLeft, q.BottomRight }; } }

    public class Patch { public BitmapSource Image; public Rect At; }
    /// 這一塊在底圖上是哪些像素
    static Int32Rect Pixels(BitmapSource b, double k, Rect r) { double l = Math.Max(0, Math.Floor(r.X * k)), t = Math.Max(0, Math.Floor(r.Y * k)), e = Math.Min(b.PixelWidth, Math.Ceiling(r.Right * k)), f = Math.Min(b.PixelHeight, Math.Ceiling(r.Bottom * k)); return e - l < 1 || f - t < 1 ? Int32Rect.Empty : new Int32Rect((int)l, (int)t, (int)(e - l), (int)(f - t)); }
    public Patch Make(BitmapSource b, double k) { return Tool == Tool.mosaic ? Blocks(b, k) : Glow(b, k); }
    /// 很小的一張，放大時不平滑就是馬賽克。格子的顏色另外加一點亂數，沒辦法從格子倒推回原字
    Patch Blocks(BitmapSource b, double k) {
        var q = Pixels(b, k, Rect); if (q.IsEmpty || q.Width < 2 || q.Height < 2) return null; double cell = new[] { 8.0, 10, 13, 18, 26 }[Size] * k; int w = Math.Max(1, (int)Math.Ceiling(q.Width / cell)), h = Math.Max(1, (int)Math.Ceiling(q.Height / cell)); var src = Pic.Bytes(b, q); var d = new byte[w * h * 4]; var id = Id.ToByteArray(); var rnd = new Random(BitConverter.ToInt32(id, 0) ^ BitConverter.ToInt32(id, 8));
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            int x0 = x * q.Width / w, x1 = Math.Max(x0 + 1, (x + 1) * q.Width / w), y0 = y * q.Height / h, y1 = Math.Max(y0 + 1, (y + 1) * q.Height / h); long r = 0, g = 0, u = 0, n = 0; for (int j = y0; j < y1; j++) for (int i = x0; i < x1; i++) { int o = (j * q.Width + i) * 4; u += src[o]; g += src[o + 1]; r += src[o + 2]; n++; }
            int add = rnd.Next(23) - 11, z = (y * w + x) * 4; d[z] = Cut(u / n + add); d[z + 1] = Cut(g / n + add); d[z + 2] = Cut(r / n + add); d[z + 3] = 255;
        } return new Patch { Image = Pic.Make(w, h, PixelFormats.Bgr32, d), At = new Rect(q.X / k, q.Y / k, q.Width / k, q.Height / k) };
    }
    static byte Cut(long v) { return (byte)Math.Max(0, Math.Min(255, v)); }
    /// 螢光筆：和底圖相乘，字才不會被蓋掉
    Patch Glow(BitmapSource b, double k) {
        var r = Rect; r.Inflate(Wide / 2 + 1, Wide / 2 + 1); var q = Pixels(b, k, r); if (q.IsEmpty) return null; var line = Pic.Draw(q.Width, q.Height, dc => { dc.PushTransform(new MatrixTransform(k, 0, 0, k, -q.X, -q.Y)); dc.DrawGeometry(null, Shape.Line(Brushes.White, Wide), Path()); }); var a = Pic.Bytes(line, new Int32Rect(0, 0, q.Width, q.Height)); var s = Pic.Bytes(b, q);
        int cb = 255 + Color.B, cg = 255 + Color.G, cr = 255 + Color.R; for (int i = 0; i < a.Length; i += 4) { int m = a[i + 3]; if (m == 0) { a[i] = a[i + 1] = a[i + 2] = 0; continue; } a[i] = (byte)(s[i] * cb / 510 * m / 255); a[i + 1] = (byte)(s[i + 1] * cg / 510 * m / 255); a[i + 2] = (byte)(s[i + 2] * cr / 510 * m / 255); }
        return new Patch { Image = Pic.Make(q.Width, q.Height, PixelFormats.Pbgra32, a), At = new Rect(q.X / k, q.Y / k, q.Width / k, q.Height / k) };
    }
    /// 螢光筆永遠在最下面
    public static IEnumerable<Mark> Order(IEnumerable<Mark> l) { return l.Where(m => m.Tool == Tool.marker).Concat(l.Where(m => m.Tool != Tool.marker)); }
    /// 把標註畫進圖裡，順便裁切
    public static BitmapSource Bake(BitmapSource b, double k, List<Mark> marks, Rect? crop) {
        int w = b.PixelWidth, h = b.PixelHeight; var q = new Int32Rect(0, 0, w, h); if (crop != null) { var r = crop.Value; int l = (int)Math.Max(0, Math.Round(r.X * k)), t = (int)Math.Max(0, Math.Round(r.Y * k)); q = new Int32Rect(l, t, Math.Max(1, (int)Math.Min(w - l, Math.Round(r.Width * k))), Math.Max(1, (int)Math.Min(h - t, Math.Round(r.Height * k)))); }
        var part = q.Width == w && q.Height == h ? b : Pic.Crop(b, new Rect(q.X, q.Y, q.Width, q.Height)); if (marks.Count == 0) return part;
        // 一次畫太高會畫不出來，切成幾段畫好再接起來
        const int step = 4000; bool solid = Pic.Four(b).Format == PixelFormats.Bgr32; var all = new byte[q.Width * q.Height * 4];
        for (int y = 0; y < q.Height; y += step) {
            int n = Math.Min(step, q.Height - y); var slice = n == q.Height ? part : Pic.Crop(part, new Rect(0, y, q.Width, n)); int top = y; var i = Pic.Draw(q.Width, n, dc => { var g = new DrawingGroup(); RenderOptions.SetBitmapScalingMode(g, BitmapScalingMode.NearestNeighbor); using (var c = g.Open()) Pic.Put(c, slice, new Rect(0, 0, q.Width, n)); dc.DrawDrawing(g); dc.PushTransform(new MatrixTransform(k, 0, 0, k, -q.X, -q.Y - top)); foreach (var m in Order(marks)) m.Draw(dc, x => x.Make(b, k)); });
            i.CopyPixels(all, q.Width * 4, y * q.Width * 4);
        }
        return Pic.Make(q.Width, q.Height, solid ? PixelFormats.Bgr32 : PixelFormats.Pbgra32, all);
    }
}
