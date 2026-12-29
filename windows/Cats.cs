using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Media;

/// 六種貓。樣子照 Mac 版的 Note.swift；臉照原始大小畫（往上是正的，紙的上緣是 0），最後一起縮
class Cat {
    static readonly string[] names = { "white", "orange", "calico", "grey", "black", "siamese" };
    public int N; public Brush Paper, Inner, Mark, Ink, Collar, Words; public Color CollarColor { get { return ((SolidColorBrush)Collar).Color; } } public string Id { get { return names[N]; } }
    public static readonly Cat[] All = Enumerable.Range(0, 6).Select(n => new Cat {
        N = n, Paper = Shape.Fill(new[] { "#FFFEFB", "#FFD9A8", "#FFFBF3", "#D3D9E2", "#3E4049", "#F7EBDB" }[n]), Inner = Shape.Fill(new[] { "#FFB8A8", "#FFB39A", "#FFB8A8", "#F3B9BC", "#8C6A72", "#C79A8C" }[n]), Mark = Shape.Fill(new[] { "#00000000", "#F2A355", "#F2A65E", "#9FA9B8", "#00000000", "#7A5A4C" }[n]),
        Ink = n == 4 ? Shape.Fill("#F6E7B4") : Shape.Ink, Collar = Shape.Fill(new[] { "#FF7A59", "#4FA3A0", "#5B8DD9", "#E8798F", "#FF7A59", "#5B8DD9" }[n]), Words = n == 4 ? Shape.Grey(1, .72) : Shape.Grey(n == 0 ? .48 : .36, 1) }).ToArray();
    /// 輪流換；設定裡關掉就一律白貓
    public static Cat Next() { if (!Prefs.On("cats")) return All[0]; int n = Math.Min(5, Math.Max(0, Prefs.Int("cat"))); Prefs.Set("cat", (n + 1) % 6); return All[n]; }
    public Cat After { get { return All[(N + 1) % 6]; } }

    static Geometry Oval(double x, double y, double w, double h) { var g = new EllipseGeometry(new Rect(x, y, w, h)); g.Freeze(); return g; }
    static readonly Geometry coat = Shape.Loop(0, -8, 30, 10, 29, 6.5, 36, 7, 7, 54, 7, 7, 80, 29, 6.5, 90, 0, 9, 90, -34, .1, 0, -34, .1), left = Shape.Loop(15.5, 18, 2.5, 12.5, 4, 2.5, 27, 8.5, 2.5), right = Shape.Loop(74.5, 18, 2.5, 77.5, 4, 2.5, 63, 8.5, 2.5),
        lines = Shape.Parse("M45,-16 C45,-22 39,-22 39,-18 M45,-16 C45,-22 51,-22 51,-18 M20,-16 L11.5,-14.8 M20,-20 L11.5,-21.2 M70,-16 L78.5,-14.8 M70,-20 L78.5,-21.2"), wink = Shape.Parse("M56,-13 C57.5,-9 62.5,-9 64,-13");
    /// 收起來時只剩的一顆頭；HeadBox 是整顆含鈴鐺的範圍
    public static readonly Geometry Head = Shape.Loop(-2, -14, 24, 10, 29, 6.5, 36, 7, 7, 54, 7, 7, 80, 29, 6.5, 92, -14, 24, 80, -39, 24, 10, -39, 24);
    static readonly Geometry paw = Shape.Parse("M0,0.7 C1.7,0.7 3.2,-1.4 3.5,-3.1 C3.9,-5.4 1.6,-4.7 0,-4.3 C-1.6,-4.7 -3.9,-5.4 -3.5,-3.1 C-3.2,-1.4 -1.7,0.7 0,0.7 Z");
    /// at 是紙的上緣最左邊
    public void Face(DrawingContext dc, Point at, double k, bool winking) {
        dc.PushTransform(new MatrixTransform(k, 0, 0, -k, at.X, at.Y)); dc.PushClip(coat); var stripe = Shape.Line(Mark, 3.4);
        if (N == 1 || N == 3) { dc.DrawLine(stripe, new Point(45, 6), new Point(45, -1)); foreach (int s in new[] { -1, 1 }) dc.DrawLine(stripe, new Point(45 + s * 7.5, 6), new Point(45 + s * 7, .5)); }
        if (N == 2) { dc.DrawGeometry(Mark, null, Oval(-6, -9, 40, 44)); dc.DrawGeometry(Shape.Fill("#54525C"), null, Oval(58, -1, 40, 40)); }
        if (N == 5) { foreach (int s in new[] { -1, 1 }) dc.DrawGeometry(Mark, null, Oval(45 + s * 35 - 15, 3, 30, 40)); dc.PushOpacity(.32); dc.DrawGeometry(Mark, null, Oval(33, -26, 24, 19)); dc.Pop(); }
        dc.Pop(); var pen = Shape.Line(Ink, 1.4); dc.DrawGeometry(Inner, null, left); dc.DrawGeometry(Inner, null, right);
        dc.DrawEllipse(Ink, null, new Point(30, -12), 3, 3); if (winking) dc.DrawGeometry(null, Shape.Line(Ink, 1.8), wink); else dc.DrawEllipse(Ink, null, new Point(60, -12), 3, 3);
        dc.DrawEllipse(Ink, null, new Point(45, -14.9), 1.8, 1.3); dc.DrawGeometry(null, pen, lines); dc.DrawLine(Shape.Line(Collar, 3), new Point(26, -33), new Point(64, -33));
        var dark = Shape.Line(Shape.Ink, 1.1); dc.DrawEllipse(Shape.Fill("#FFCC52"), dark, new Point(45, -38), 5.5, 5.5); dc.DrawLine(dark, new Point(40.5, -37.2), new Point(49.5, -37.2)); dc.DrawEllipse(Shape.Ink, null, new Point(45, -40.3), 1.2, 1.2); dc.Pop();
    }
    /// 一個腳印，腳趾朝上
    public static void Paw(DrawingContext dc, Point at, Brush b, double turn, double k = 1) {
        dc.PushTransform(new MatrixTransform(k, 0, 0, -k, at.X, at.Y)); dc.PushTransform(new RotateTransform(turn)); dc.DrawGeometry(b, null, paw);
        foreach (var t in new[] { new[] { -4.4, .5, 26 }, new[] { -1.65, 3.2, 7 }, new[] { 1.65, 3.2, -7 }, new[] { 4.4, .5, -26 } }) { dc.PushTransform(new RotateTransform(t[2], t[0], t[1])); dc.DrawEllipse(b, null, new Point(t[0], t[1]), 1.15, 1.6); dc.Pop(); } dc.Pop(); dc.Pop();
    }
}

static class Shape {
    /// 貓頭縮到多大（1＝原始大小）；耳朵和上面那條邊跟著它
    public const double K = .52, Ear = 15, Strip = 18, Edge = 5, Round = 16;
    public static readonly Brush Ink = Fill("#3D4054"), Coral = Fill("#FF7A59");
    public static Geometry Parse(string d) { var g = Geometry.Parse("F1 " + d); g.Freeze(); return g; }
    public static Brush Fill(string hex) { return Fill((Color)ColorConverter.ConvertFromString(hex)); }
    public static Brush Fill(Color c) { var b = new SolidColorBrush(c); b.Freeze(); return b; }
    public static Brush Grey(double v, double a) { byte g = (byte)Math.Round(v * 255); return Fill(Color.FromArgb((byte)Math.Round(a * 255), g, g, g)); }
    public static Pen Line(Brush b, double w) { var p = new Pen(b, w) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round, LineJoin = PenLineJoin.Round }; p.Freeze(); return p; }
    /// 頂點加圓角半徑，圍成一圈（x、y、半徑，三個一組）
    public static Geometry Loop(params double[] q) {
        int n = q.Length / 3; var g = new StreamGeometry(); Func<int, Point> at = i => new Point(q[(i + n) % n * 3], q[(i + n) % n * 3 + 1]);
        using (var c = g.Open()) for (int i = 0; i < n; i++) {
            Point p = at(i); Vector a = at(i - 1) - p, b = at(i + 1) - p; a.Normalize(); b.Normalize(); double r = q[i * 3 + 2], turn = Math.Acos(Math.Max(-1, Math.Min(1, a * b))), t = r / Math.Tan(turn / 2);
            if (i == 0) c.BeginFigure(p + a * t, true, true); else c.LineTo(p + a * t, true, true);
            c.ArcTo(p + b * t, new Size(r, r), 0, false, Vector.CrossProduct(a, b) < 0 ? SweepDirection.Clockwise : SweepDirection.Counterclockwise, true, true);
        }
        g.FillRule = FillRule.Nonzero; g.Freeze(); return g;
    }
    /// 整張便利貼的外框；上緣是耳尖
    public static Geometry Outline(double w, double h) {
        double k = K, t = Ear; return Loop(0, t + 8 * k, 30 * k, 10 * k, t - 29 * k, 6.5 * k, 36 * k, t - 7 * k, 7 * k, 54 * k, t - 7 * k, 7 * k, 80 * k, t - 29 * k, 6.5 * k, 90 * k, t, 9 * k, w, t, Round, w, h, Round, 0, h, Round);
    }
    public static Geometry Moved(Geometry g, Transform t) { var o = PathGeometry.CreateFromGeometry(g); o.Transform = t; var f = o.GetFlattenedPathGeometry(.05, ToleranceType.Absolute); f.FillRule = FillRule.Nonzero; f.Freeze(); return f; }
    /// 倒數用的實心貓頭
    public static readonly Geometry Sticker = Parse("M56,104 L30,104 C12,104 0,92 0,74 L0,12 C0,1 9,-3 16,3 C24,11 31,14 40,14 L72,14 C81,14 88,11 96,3 C103,-3 112,1 112,12 L112,74 C112,92 100,104 82,104 Z");
}

/// 工作列那隻貓：貓形貼紙、右下翹角、眨一下眼。格子是 36×36
static class Sticker {
    static readonly Geometry outline = Shape.Parse("M33,21 L33,7.2 C33,4.3 30.2,3.3 28.2,5 L24.3,8.4 L11.7,8.4 L7.8,5 C5.8,3.3 3,4.3 3,7.2 L3,25.5 A7,7 0 0 0 10,32.5 L21.5,32.5"), body = Shape.Parse("M33,21 L33,7.2 C33,4.3 30.2,3.3 28.2,5 L24.3,8.4 L11.7,8.4 L7.8,5 C5.8,3.3 3,4.3 3,7.2 L3,25.5 A7,7 0 0 0 10,32.5 L21.5,32.5 Z"),
        peel = Shape.Parse("M33,21 L21.5,32.5 L21.5,27 A6,6 0 0 1 27.5,21 Z"), wink = Shape.Parse("M18.6,18.8 C19.6,16.9 22.6,16.9 23.6,18.8");
    public static void Draw(DrawingContext dc, double side, Brush line, Brush face, Brush eye) {
        dc.PushTransform(new ScaleTransform(side / 36, side / 36)); if (face != null) dc.DrawGeometry(face, null, body); dc.DrawGeometry(null, Shape.Line(line, 3), outline); dc.DrawGeometry(line, Shape.Line(line, 2.4), peel); dc.DrawEllipse(eye, null, new Point(11.6, 18), 2.5, 2.5); dc.DrawGeometry(null, Shape.Line(eye, 2.3), wink); dc.Pop();
    }
    /// 工作列用的圖示。平常黑白跟著工作列；錄影時整隻變紅，暫停變橘
    public static System.Drawing.Icon Icon(bool recording, bool paused) {
        int n = System.Windows.Forms.SystemInformation.SmallIconSize.Width; bool colour = Prefs.On("color"); Brush line = recording ? Shape.Fill(paused ? "#FF9E1A" : "#FF453A") : colour ? Shape.Coral : Native.DarkBar ? Brushes.White : Shape.Grey(.1, 1), face = !recording && colour ? Shape.Fill("#FFF6EA") : null;
        var i = Pic.Draw(n, n, dc => Draw(dc, n, line, face, face == null ? line : Shape.Fill("#2B334F"))); var png = Pic.Png(i, 1);
        var m = new System.IO.MemoryStream(); var w = new System.IO.BinaryWriter(m); w.Write((short)0); w.Write((short)1); w.Write((short)1); w.Write((byte)n); w.Write((byte)n); w.Write((short)0); w.Write((short)1); w.Write((short)32); w.Write(png.Length); w.Write(22); w.Write(png); m.Position = 0; return new System.Drawing.Icon(m);
    }
}

/// 圓潤的線條圖示，24 點的格子，選單和控制列都用
static class Icons {
    static readonly Dictionary<string, string> D = new Dictionary<string, string> {
        { "all", "M4.4,12A7.6,7.6 0 1 1 19.6,12A7.6,7.6 0 1 1 4.4,12M10.7,9.9L12.4,8.7V15.3" }, { "area", "M4.6,8.8V8A3.6,3.6 0 0 1 8.2,4.6H8.8M15.2,4.6H16A3.6,3.6 0 0 1 19.4,8.2V8.8M19.4,15.2V16A3.6,3.6 0 0 1 15.8,19.4H15.2M8.8,19.4H8A3.6,3.6 0 0 1 4.6,15.8V15.2" },
        { "last", "M11.4,19.57A7.2,7.2 0 0 1 13.86,5.45M11.4,2.9L14.4,5.3L11.9,8.2" }, { "screen", "M7,5H17A3,3 0 0 1 20,8V13A3,3 0 0 1 17,16H7A3,3 0 0 1 4,13V8A3,3 0 0 1 7,5ZM12,16V19M8.8,19.2H15.2" }, { "window", "M7.6,5.2H16.4A3.6,3.6 0 0 1 20,8.8V15.2A3.6,3.6 0 0 1 16.4,18.8H7.6A3.6,3.6 0 0 1 4,15.2V8.8A3.6,3.6 0 0 1 7.6,5.2Z" },
        { "scroll", "M12,8.4V19M7.6,14.8L12,19.2L16.4,14.8" }, { "timer", "M12,5.4A7.2,7.2 0 1 1 6.65,7.78M12,5.4V8.2M12,12.8L8.9,10.4" }, { "record", "M6.6,6.8H11.8A3.2,3.2 0 0 1 15,10V14A3.2,3.2 0 0 1 11.8,17.2H6.6A3.2,3.2 0 0 1 3.4,14V10A3.2,3.2 0 0 1 6.6,6.8ZM17.4,11L20.6,8.8V15.2L17.4,13Z" },
        { "edit", "M4.8,19.2L5.8,14.8L14.6,6C16.9,3.7 20.3,7.1 18,9.4L9.2,18.2ZM12.7,7.9L16.1,11.3" }, { "paste", "M11.8,8.4H16.4A3.2,3.2 0 0 1 19.6,11.6V16.6A3.2,3.2 0 0 1 16.4,19.8H11.8A3.2,3.2 0 0 1 8.6,16.6V11.6A3.2,3.2 0 0 1 11.8,8.4ZM5.6,15.4C4.8,15.4 4.4,15 4.4,14.2V7.4A3.2,3.2 0 0 1 7.6,4.2H12C14,4.2 15.2,4.6 15.2,5.4" },
        { "pin", "M9.4,4.4H14.6V9.6C14.6,11.2 16.8,11.4 16.8,13.4H7.2C7.2,11.4 9.4,11.2 9.4,9.6ZM12,13.4V20" }, { "back", "M6.07,8.96A7.2,7.2 0 1 1 6.7,16.13M3.3,6L5.7,9.4L9.4,7.7M12.6,8.2V12.3L15.4,13.9" }, { "close", "M6.6,6.6L17.4,17.4M17.4,6.6L6.6,17.4" }, { "down", "M7.6,10L12,14.4L16.4,10" }, { "check", "M5.4,12.6L10,17L18.6,7.4" },
        { "gear", "M4.4,7.4H12.4M17.4,7.4H19.6M12.4,7.4a2.5,2.5 0 1 0 5,0a2.5,2.5 0 1 0 -5,0M4.4,16.6H6.6M11.6,16.6H19.6M6.6,16.6a2.5,2.5 0 1 0 5,0a2.5,2.5 0 1 0 -5,0" }, { "keys", "M6.6,6.4H17.4A3,3 0 0 1 20.4,9.4V14.6A3,3 0 0 1 17.4,17.6H6.6A3,3 0 0 1 3.6,14.6V9.4A3,3 0 0 1 6.6,6.4ZM7.4,10.2H7.41M10.5,10.2H10.51M13.6,10.2H13.61M16.7,10.2H16.71M8.6,14H15.4" },
        { "camera", "M8.6,7.2L9.8,5.2H14.2L15.4,7.2H17.4A3,3 0 0 1 20.4,10.2V15.6A3,3 0 0 1 17.4,18.6H6.6A3,3 0 0 1 3.6,15.6V10.2A3,3 0 0 1 6.6,7.2ZM8.8,12.7A3.2,3.2 0 1 1 15.2,12.7A3.2,3.2 0 1 1 8.8,12.7" },
        { "mic", "M12,3.8A2.8,2.8 0 0 1 14.8,6.6V11.4A2.8,2.8 0 0 1 9.2,11.4V6.6A2.8,2.8 0 0 1 12,3.8ZM6.2,11.2A5.8,5.8 0 0 0 17.8,11.2M12,17V20.2" }, { "speaker", "M4.4,9.8H7.4L11.6,6.2V17.8L7.4,14.2H4.4ZM14.6,9.4A4,4 0 0 1 14.6,14.6M17,7A7.2,7.2 0 0 1 17,17" }, { "pointer", "M6.4,4.6L18,11.2L12.8,12.8L10.4,17.8Z" }, { "clicks", "M10.2,10L18.8,13.8L15.2,15.2L13.6,18.8ZM8.4,4.4V6.6M4.4,8.4H6.6M5.6,5.6L7.2,7.2M11.6,5.6L10.4,6.8M5.6,11.6L6.8,10.4" },
        { "pause", "M9,6.4V17.6M15,6.4V17.6" }, { "play", "M8.4,5.8L18.2,12L8.4,18.2Z" }, { "again", "M7.2,7.2A6.8,6.8 0 1 1 5.2,12M7.4,3.8V7.4H3.8" }, { "trash", "M4.6,7H19.4M9,6.8C9.2,3.2 14.8,3.2 15,6.8M6.6,7.2L7.3,17.2C7.5,19 8.6,20 10.4,20H13.6C15.4,20 16.5,19 16.7,17.2L17.4,7.2M10.3,11L10.5,16M13.7,11L13.5,16" },
        { "undo", "M8.6,4.8L4.6,8.8L8.6,12.8M5,8.8H14.4A4.9,4.9 0 0 1 14.4,18.6H8" }, { "redo", "M15.4,4.8L19.4,8.8L15.4,12.8M19,8.8H9.6A4.9,4.9 0 0 0 9.6,18.6H16" }, { "cut", "M4.6,7.4a2.6,2.6 0 1 0 5.2,0a2.6,2.6 0 1 0 -5.2,0M4.6,16.6a2.6,2.6 0 1 0 5.2,0a2.6,2.6 0 1 0 -5.2,0M9.4,9L19.4,17M9.4,15L19.4,7" },
        { "tool.pick", "M7,4.6L18.2,12L12.8,13.2L10,18.4Z" }, { "tool.crop", "M7.4,3.8V16.6H20.2M3.8,7.4H16.6V20.2" }, { "tool.box", "M6.4,6.4H17.6A1.8,1.8 0 0 1 19.4,8.2V15.8A1.8,1.8 0 0 1 17.6,17.6H6.4A1.8,1.8 0 0 1 4.6,15.8V8.2A1.8,1.8 0 0 1 6.4,6.4Z" }, { "tool.oval", "M4.8,12A7.2,7.2 0 1 1 19.2,12A7.2,7.2 0 1 1 4.8,12" }, { "tool.arrow", "M6,18L18,6M9.6,6H18V14.4" }, { "tool.line", "M6,18L18,6" }, { "tool.text", "M6,8V5.8H18V8M12,5.8V18.6M9.6,18.6H14.4" },
        { "tool.number", "M4.8,12A7.2,7.2 0 1 1 19.2,12A7.2,7.2 0 1 1 4.8,12M10.8,10L12.4,8.9V15.1" }, { "tool.pen", "M4.8,14.6C7,8.6 10,5.6 10.8,7.2C11.8,9.2 7.4,15.8 9.4,16.8C11.4,17.8 14,10.6 15.6,11.6C17.2,12.6 14.6,16.4 16.4,17C17.6,17.4 18.6,16.2 19.4,15" }, { "tool.marker", "M8,13.4L14.8,5.4L18.8,8.8L12,16.8ZM8,13.4L6.8,17.4L8.4,18.6L12,16.8M4.6,20.4H19.4" }, { "fill", "M6.4,5H17.6A1.4,1.4 0 0 1 19,6.4V17.6A1.4,1.4 0 0 1 17.6,19H6.4A1.4,1.4 0 0 1 5,17.6V6.4A1.4,1.4 0 0 1 6.4,5Z" },
    };
    static readonly Dictionary<string, Geometry> made = new Dictionary<string, Geometry>();
    public static bool Has(string n) { return D.ContainsKey(n) || n == "note" || n == "tool.mosaic"; }
    public static void Draw(DrawingContext dc, string n, Brush b, double side, double w = 1.7, bool solid = false) {
        double k = side / 24; dc.PushTransform(new ScaleTransform(k, k)); if (n == "pin") dc.PushTransform(new RotateTransform(40, 12, 12)); var p = Shape.Line(b, w);
        if (n == "note") { dc.DrawGeometry(null, p, Shape.Loop(4, 19.4, 3.4, 4, 9.4, 1.6, 4.9, 3.6, 1.3, 8.4, 7, .8, 11, 7, .8, 14.5, 3.6, 1.3, 15.4, 8.4, 1, 20, 8.4, 3, 20, 19.4, 3.4)); dc.DrawLine(p, new Point(8, 13), new Point(15.8, 13)); dc.DrawLine(p, new Point(8, 16), new Point(12.4, 16)); }
        else if (n == "tool.mosaic") { for (int i = 0; i < 9; i++) if (i % 2 == 0) dc.DrawRectangle(b, null, new Rect(5 + i % 3 * 4.7, 5 + i / 3 * 4.7, 4.7, 4.7)); dc.DrawRoundedRectangle(null, p, new Rect(4.4, 4.4, 15.2, 15.2), 2, 2); }
        else { Geometry g; if (!made.TryGetValue(n, out g)) made[n] = g = Shape.Parse(D[n]); dc.DrawGeometry(solid ? b : null, p, g); }
        if (n == "window") foreach (double x in new[] { 7.4, 10, 12.6 }) dc.DrawEllipse(b, null, new Point(x, 8.5), .85, .85); if (n == "scroll") dc.DrawEllipse(b, null, new Point(12, 4.9), 1.05, 1.05);
        if (n == "last") foreach (double a in new[] { -38.0, -8, 22, 52 }) dc.DrawEllipse(b, null, new Point(12 + 7.2 * Math.Cos(a * Math.PI / 180), 12.4 + 7.2 * Math.Sin(a * Math.PI / 180)), .95, .95);
        if (n == "pin") dc.Pop(); dc.Pop();
    }
}
/// 一個圖示
class Glyph : FrameworkElement {
    string name; Brush ink; readonly double weight; bool solid;
    public Glyph(string n, double side, Brush b, double w = 1.7, bool fill = false) { name = n; ink = b; weight = w; solid = fill; Width = Height = side; IsHitTestVisible = false; }
    public Brush Ink { set { ink = value; InvalidateVisual(); } } public string Name_ { set { name = value; InvalidateVisual(); } } public bool Solid { set { solid = value; InvalidateVisual(); } }
    protected override void OnRender(DrawingContext dc) { if (name != null) Icons.Draw(dc, name, ink, Width, weight, solid); }
}
