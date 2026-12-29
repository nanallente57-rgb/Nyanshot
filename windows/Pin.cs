using System;
using static Words;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

/// 貼在畫面上的東西：截圖、圖檔、剪貼簿裡的圖或文字。預設是貓貓便利貼，也可以只留圖片本身
class Pin : Ghost {
    public static readonly List<Pin> All = new List<Pin>(); const double Air = 14; readonly BitmapSource image; readonly double k; readonly Size full; readonly string words; readonly bool bare; Cat cat; double zoom = 1; public bool Small { get; private set; }
    readonly Canvas all = new Canvas(); readonly System.Windows.Shapes.Path paper; readonly Border pic, plate; readonly Card.Face face; readonly TextBlock sign; Knob x; readonly Dimmer dim; readonly Grip grip = new Grip(); readonly DispatcherTimer hush = new DispatcherTimer { Interval = TimeSpan.FromSeconds(.9) }; bool over; Point? home, headAt;

    public static void Show_(BitmapSource i, double k, Mon m, Cat c = null, string words = null, Point? at = null) { var n = new Pin(i, k, c ?? Cat.Next(), words, m); All.Add(n); n.Start(m, at); }
    Pin(BitmapSource i, double scale, Cat c, string w, Mon m) {
        Seen = true; image = i; k = scale; words = w; cat = c; bare = !Prefs.On("pinCat"); full = new Size(i.PixelWidth / k, i.PixelHeight / k); zoom = Math.Min(1, Math.Min(m.Work.Width / m.K * .6 / full.Width, m.Work.Height / m.K * .7 / full.Height)); Content = all; Focusable = true;
        paper = new System.Windows.Shapes.Path { Effect = Shade() }; all.Children.Add(paper); double soft = bare ? 7 : Shape.Round - Shape.Edge; var b = new ImageBrush(i) { Stretch = Stretch.Uniform }; RenderOptions.SetBitmapScalingMode(b, BitmapScalingMode.HighQuality); pic = new Border { CornerRadius = new CornerRadius(soft), Background = bare ? null : Brushes.White, BorderBrush = Shape.Grey(0, bare ? .25 : .1), BorderThickness = new Thickness(.6), Child = new Border { CornerRadius = new CornerRadius(soft), Background = b } }; if (bare) pic.Effect = Shade(); all.Children.Add(pic);
        all.Children.Add(face = new Card.Face(c)); all.Children.Add(grip); plate = new Border { Background = Shape.Grey(0, .6), CornerRadius = new CornerRadius(11), Width = 52, Height = 22, Opacity = 0, IsHitTestVisible = false }; all.Children.Add(plate); double z = bare ? 22 : 16; x = new Knob(null, "close", T("close"), z, z, Shut) { Opacity = 0 }; all.Children.Add(x); dim = new Dimmer(v => Clear(v)) { Opacity = 0, Bed = bare }; all.Children.Add(dim); sign = Look.Text("", 10.5, null, true); sign.IsHitTestVisible = false; sign.Opacity = 0; sign.Width = 52; all.Children.Add(sign);
        hush.Tick += delegate { hush.Stop(); sign.Opacity = plate.Opacity = 0; Tools(over); }; MouseEnter += delegate { over = true; if (!Small) Tools(true); face.Wink(true); }; MouseLeave += delegate { over = false; if (!Small && pull == null && !dim.IsMouseCaptured) Tools(false); face.Wink(false); };
        MouseLeftButtonDown += Pressed; MouseMove += Moved; MouseLeftButtonUp += Released; MouseRightButtonUp += delegate { Menu(); }; MouseWheel += (s, e) => { double d = e.Delta / 1200.0; if (Native.Alt) Clear(Opacity + d); else ZoomBy(Math.Max(.5, 1 + d)); }; KeyDown += Keyed; Closed += delegate { All.Remove(this); hush.Stop(); }; Dress();
    }
    static DropShadowEffect Shade() { return new DropShadowEffect { BlurRadius = 11, ShadowDepth = 2.5, Direction = 270, Opacity = .34 }; }
    void Start(Mon m, Point? at) {
        // 指定位置就放在那附近；同一個地方已經有了就往右下錯開一點
        Appear(m, z => { double s = m.K; var o = at == null ? new Point(m.Work.X + (m.Work.Width - z.Width) / 2, m.Work.Y + (m.Work.Height - z.Height) / 2) : new Point(at.Value.X - z.Width / 2, at.Value.Y - z.Height / 2); while (All.Any(p => p != this && (Native.Box(p).TopLeft - o).Length < 14 * s)) o += new Vector(24 * s, 24 * s); double e = (8 - Air) * s; return new Point(Math.Max(m.Work.X + e, Math.Min(o.X, m.Work.Right - z.Width - e)), Math.Max(m.Work.Y + e, Math.Min(o.Y, m.Work.Bottom - z.Height - e))); }); Hello();
    }
    void Hello() { App.Later(.35, () => { face.Wink(true); App.Later(.28, () => { if (!over) face.Wink(false); }); }); }

    /// 圖放大縮小，貓不變。不含外面留給影子的
    Size Room(double z) { double w = Math.Round(full.Width * z), h = Math.Round(full.Height * z); return bare ? new Size(Math.Max(60, w), Math.Max(40, h)) : new Size(Math.Max(96, w + Shape.Edge * 2), Math.Max(20, h) + Shape.Edge + Shape.Strip + Shape.Ear); }
    static readonly Size head = new Size(Math.Ceiling(96 * Shape.K), Math.Ceiling(74 * Shape.K)); static readonly Point seat = new Point(Math.Ceiling(3 * Shape.K), Math.Ceiling(28 * Shape.K));
    /// 換上這隻貓的毛色和臉；收起來時只有一顆頭
    void Dress() {
        bool cats = Small || !bare; paper.Fill = cat.Paper; paper.Visibility = face.Visibility = cats ? Visibility.Visible : Visibility.Collapsed; foreach (var v in new UIElement[] { pic, grip, x, dim, sign, plate }) v.Visibility = Small ? Visibility.Collapsed : Visibility.Visible; face.Cat = cat; x.Tint = bare ? Shape.Coral : cat.Collar; dim.Tint = bare ? Brushes.White : cat.Collar; sign.Foreground = bare ? Brushes.White : cat.Words; sign.TextAlignment = bare ? TextAlignment.Center : TextAlignment.Right; ToolTip = Small ? words == null ? T("pin.openTip") : words.Substring(0, Math.Min(80, words.Length)) : null; Lay();
    }
    static void Put(UIElement e, double a, double b) { Canvas.SetLeft(e, a + Air); Canvas.SetTop(e, b + Air); }
    void Lay() {
        var z = Small ? head : Room(zoom); all.Width = z.Width + Air * 2; all.Height = z.Height + Air * 2; if (Small) { var m = new MatrixTransform(Shape.K, 0, 0, -Shape.K, seat.X, seat.Y); paper.Data = Shape.Moved(Cat.Head, m); Put(paper, 0, 0); Put(face, seat.X, seat.Y); return; }
        double w = z.Width, h = z.Height, right = w - 7, mid; if (bare) { pic.Width = w; pic.Height = h; Put(pic, 0, 0); mid = 18; Put(x, 7, 7); } else { paper.Data = Shape.Outline(w, h); Put(paper, 0, 0); Put(face, 0, Shape.Ear); pic.Width = w - Shape.Edge * 2; pic.Height = h - Shape.Ear - Shape.Strip - Shape.Edge; Put(pic, Shape.Edge, Shape.Ear + Shape.Strip); mid = Shape.Ear + Math.Round(Shape.Strip / 2 + .5); Put(x, w - 23, mid - 8); right = w - 29; }
        double room = right - (bare ? 40 : 50); dim.Visibility = room < 70 ? Visibility.Collapsed : Visibility.Visible; Put(dim, right - 74, mid - 9); if (bare) { Put(plate, Math.Round(w / 2 - 26), Math.Round(h / 2 - 11)); Put(sign, Math.Round(w / 2 - 26), Math.Round(h / 2 - 8)); } else Put(sign, right - 52, mid - 8); Put(grip, w - (bare ? 17 : 21), h - (bare ? 17 : 21));
    }
    void Tools(bool on) { double a = on ? 1 : 0; x.BeginAnimation(OpacityProperty, new DoubleAnimation(a, TimeSpan.FromSeconds(.12))); dim.BeginAnimation(OpacityProperty, new DoubleAnimation(hush.IsEnabled && !dim.IsMouseCaptured ? 0 : a, TimeSpan.FromSeconds(.12))); grip.Opacity = a; }
    /// 縮放、調淡時寫一下幾％
    void Told(string s) { if (Small || dim.IsMouseCaptured) return; hush.Stop(); sign.Text = s; sign.Opacity = 1; if (bare) plate.Opacity = 1; hush.Start(); Tools(over); }

    // 操作

    public void Shut() { Close(); }
    void CopyIt() { if (words != null) try { Clipboard.SetText(words); } catch (System.Runtime.InteropServices.COMException) { } else new Item(image, k).Copy(); }
    /// 不透明度，最淡留兩成才找得到
    void Clear(double a) { a = Math.Round(Math.Min(1, Math.Max(.2, a)), 2); Opacity = a; dim.Value = a; if (!(over && dim.Visibility == Visibility.Visible)) Told(Math.Round(a * 100) + "%"); }
    void Zoom(double z) { zoom = Math.Min(4, Math.Max(60 / Math.Max(full.Width, full.Height), z)); }
    Rect Body { get { var b = Native.Box(this); double a = Air * K; return new Rect(b.X + a, b.Y + a, Math.Max(1, b.Width - a * 2), Math.Max(1, b.Height - a * 2)); } }
    void To(double left, double top) { double a = Air * K; Lay(); UpdateLayout(); Native.Move(this, left - a, top - a); }
    /// 從 f 拉成 z 倍；拉哪一邊，對面那邊就不動
    void Resize_(double z, Rect f, int sx, int sy) { Zoom(z); var n = Room(zoom); To(sx < 0 ? f.Right - n.Width * K : f.X, sy < 0 ? f.Bottom - n.Height * K : f.Y); Told(Math.Round(zoom * 100) + "%"); }
    /// 滑鼠在上面就以滑鼠那一點為中心放大縮小
    void ZoomBy(double by) { if (Small) return; var f = Body; var m = Native.Cursor(); var c = f.Contains(m) ? m : new Point(f.X + f.Width / 2, f.Y + f.Height / 2); double a = (c.X - f.X) / f.Width, b = (c.Y - f.Y) / f.Height, o = zoom; Zoom(zoom * by); if (o == zoom) return; var n = Room(zoom); To(c.X - a * n.Width * K, c.Y - b * n.Height * K); Told(Math.Round(zoom * 100) + "%"); }
    /// 收成貓頭：和展開時一樣大、也在同一個地方。從角落展開時可能要往裡面挪；沒再搬動的話，收起來時回到原來的位置
    public void Fold() {
        var f = Body; double s = K; var m = Mon.At(new Point(f.X + 20, f.Y + 20)).Work; over = false; hush.Stop(); sign.Opacity = plate.Opacity = 0; Tools(false); BeginAnimation(OpacityProperty, null);
        if (Small) { var p = new Point(f.X + seat.X * s, f.Y + (seat.Y - Shape.Ear) * s); Small = false; Dress(); var n = Room(zoom); double w = n.Width * s, h = n.Height * s, e = 8 * s, a = Math.Round(Math.Max(m.X + e, Math.Min(p.X, m.Right - w - e))), b = Math.Round(Math.Max(m.Y, Math.Min(p.Y, m.Bottom - h - e))); To(a, b); headAt = p; home = new Point(a, b); }
        else { var p = f.TopLeft; if (home != null && headAt != null && (home.Value - p).Length < 2) p = headAt.Value; home = headAt = null; Small = true; Dress(); To(p.X - seat.X * s, p.Y - (seat.Y - Shape.Ear) * s); } Hello();
    }
    void Keyed(object o, KeyEventArgs e) {
        bool c = (Keyboard.Modifiers & ModifierKeys.Control) != 0; e.Handled = true; if (e.Key == Key.Escape || c && e.Key == Key.W) Shut(); else if (c && e.Key == Key.C) CopyIt(); else if (c && e.Key == Key.S) new Item(image, k).Save(); else if (c && (e.Key == Key.OemPlus || e.Key == Key.Add)) ZoomBy(1.1); else if (c && (e.Key == Key.OemMinus || e.Key == Key.Subtract)) ZoomBy(1 / 1.1); else if (c && (e.Key == Key.D0 || e.Key == Key.NumPad0)) ZoomBy(1 / zoom); else e.Handled = false;
    }
    void Menu() {
        var f = new Flyout(190); Action<string, Action> add = (s, a) => f.Item(s, "", a, true, false); add(T("copy"), CopyIt); add(T("save"), () => new Item(image, k).Save()); f.Line(); add(T(Small ? "pin.unfold" : "pin.fold"), Fold); if (Small || !bare) add(T("pin.swap"), () => { cat = cat.After; Dress(); Hello(); }); if (!Small) add(T("pin.real"), () => ZoomBy(1 / zoom)); f.Line();
        foreach (int n in new[] { 100, 80, 60, 40, 20 }) { int v = n; f.Item(T("pin.opacity", n), "", () => Clear(v / 100.0), true, Math.Round(Opacity * 100) == n); } f.Line(); add(T("close"), Shut); if (All.Count > 1) add(T("closeAll"), () => { foreach (var p in All.ToList()) p.Close(); }); f.Open(Native.Cursor());
    }

    // 滑鼠

    class Pull { public int X, Y; public Point At; public Rect Box; public double Zoom; } Pull pull; Point? press; Point grabbed; bool dragging, headed;
    Point Inside(MouseEventArgs e) { var p = e.GetPosition(all); return new Point(p.X - Air, p.Y - Air); }
    bool OnHead(Point p) { return Small || !bare && p.X >= 0 && p.X < 92 * Shape.K && p.Y >= 0 && p.Y < Shape.Ear + Shape.Strip; }
    /// 靠近哪一邊
    int[] Side(Point p) {
        if (Small || OnHead(p)) return null; var z = Room(zoom); double y = bare ? 0 : Shape.Ear, l = p.X, g = z.Width - p.X, t = p.Y - y, b = z.Height - p.Y, c = 18, m = 6; if (Math.Min(Math.Min(l, g), Math.Min(t, b)) < 0 || !(Math.Min(Math.Min(l, g), Math.Min(t, b)) < m || g < c && b < c)) return null;
        return new[] { l < c && l <= g && (l < m || Math.Min(b, t) < m) ? -1 : g < c && (g < m || Math.Min(b, t) < m || b < c) ? 1 : 0, b < c && b <= t && (b < m || Math.Min(l, g) < m || g < c) ? 1 : t < c && (t < m || Math.Min(l, g) < m) ? -1 : 0 };
    }
    void Pressed(object o, MouseButtonEventArgs e) {
        var at = PointToScreen(e.GetPosition(this)); Activate(); Native.SetForegroundWindow(Native.Handle(this)); var p = Inside(e); var s = Side(p); headed = OnHead(p); if (s != null && (s[0] != 0 || s[1] != 0)) pull = new Pull { X = s[0], Y = s[1], At = at, Box = Body, Zoom = zoom }; else if (e.ClickCount == 2 && !headed) { Fold(); return; } else { press = at; var b = Native.Box(this); grabbed = new Point(press.Value.X - b.X, press.Value.Y - b.Y); dragging = false; } CaptureMouse();
    }
    void Moved(object o, MouseEventArgs e) {
        if (pull != null) {
            var m = Native.Cursor(); double w = full.Width * pull.Zoom * K, h = full.Height * pull.Zoom * K, dx = (m.X - pull.At.X) * pull.X, dy = (m.Y - pull.At.Y) * pull.Y; Resize_(pull.Zoom * (pull.X != 0 && pull.Y != 0 ? 1 + (w * dx + h * dy) / (w * w + h * h) : pull.X != 0 ? 1 + dx / w : 1 + dy / h), pull.Box, pull.X, pull.Y); return;   // 拉角落：照對角線算
        }
        if (press != null) { var m = Native.Cursor(); if (!dragging && (m - press.Value).Length <= 3 * K) return; dragging = true; Native.Move(this, m.X - grabbed.X, m.Y - grabbed.Y); return; }
        var s = Side(Inside(e)); var c = s == null ? Cursors.Arrow : s[0] * s[1] > 0 ? Cursors.SizeNWSE : s[0] * s[1] < 0 ? Cursors.SizeNESW : s[0] != 0 ? Cursors.SizeWE : s[1] != 0 ? Cursors.SizeNS : Cursors.Arrow; if (Cursor != c) Cursor = c;
    }
    /// 貓頭：點一下收起來／展開，按著拖是搬動
    void Released(object o, MouseButtonEventArgs e) { bool tap = press != null && !dragging && headed; press = null; pull = null; ReleaseMouseCapture(); if (tap) Fold(); }

    // 剪貼簿

    /// 圖檔、圖、文字，依序找；都沒有就回 false
    public static bool Paste() {
        if (global::Clip.Secret) return false; var m = Mon.Mouse; var p = Native.Cursor(); var l = global::Clip.Files().Take(6).Select(Pic.Read).Where(i => i != null).ToList(); if (l.Count > 0) { foreach (var i in l) Show_(i, m.K, m, null, null, p); return true; }
        var one = global::Clip.HasImage ? global::Clip.Image() : null; if (one != null) { Show_(one, m.K, m, null, null, p); return true; } string t = (global::Clip.Text() ?? "").Trim(); if (t == "") return false; Show_(Page(t, m), m.K * 2, m, null, t, p); return true;
    }
    /// 第一次打開時的招呼，貼在工作列右邊的上面
    public static void Say(string t) { var m = Mon.All.First(x => x.Id == System.Windows.Forms.Screen.PrimaryScreen.DeviceName); Show_(Page(t, m), m.K * 2, m, null, t, new Point(m.Work.Right, m.Work.Bottom)); }
    /// 把文字寫在白紙上；太長的到螢幕六成高為止，最後一行用…收尾
    static BitmapSource Page(string t, Mon m) {
        double k = m.K * 2; var f = new FormattedText(t.Length > 6000 ? t.Substring(0, 6000) : t, System.Globalization.CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, new Typeface(global::Words.Font, FontStyles.Normal, FontWeights.Normal, FontStretches.Normal), 14, Shape.Grey(.16, 1), 1) { MaxTextWidth = 320, MaxTextHeight = m.Work.Height / m.K * .6, Trimming = TextTrimming.CharacterEllipsis }; f.LineHeight = 21;
        double w = Math.Max(70, Math.Ceiling(f.WidthIncludingTrailingWhitespace)) + 24, h = Math.Ceiling(f.Height) + 24; return Pic.Draw((int)(w * k), (int)(h * k), dc => { dc.PushTransform(new ScaleTransform(k, k)); dc.DrawRectangle(Brushes.White, null, new Rect(0, 0, w, h)); dc.DrawText(f, new Point(12, 12)); dc.Pop(); });
    }

    /// 右下角兩條斜線：可以拉
    class Grip : FrameworkElement { public Grip() { Width = Height = 12; Opacity = 0; IsHitTestVisible = false; } protected override void OnRender(DrawingContext dc) { foreach (var p in new[] { Shape.Line(Shape.Grey(1, .8), 3.4), Shape.Line(Shape.Grey(.45, 1), 1.6) }) foreach (double d in new[] { 9.0, 4.5 }) dc.DrawLine(p, new Point(11 - d, 11), new Point(11, 11 - d)); } }
}

/// 調透明度：一排五個貓腳印，越多越不透明，一個是兩成
class Dimmer : FrameworkElement {
    double v = 1; Brush tint = Shape.Coral; readonly Action<double> change; public bool Bed; const double Step = 13.6;
    public Dimmer(Action<double> f) { change = f; Width = 74; Height = 18; ToolTip = T("pin.paws"); AutomationProperties.SetName(this, T("pin.pawsName")); Cursor = Cursors.Hand; }
    public double Value { set { v = value; InvalidateVisual(); } } public Brush Tint { set { tint = value; InvalidateVisual(); } }
    protected override void OnRender(DrawingContext dc) {
        dc.DrawRoundedRectangle(Bed ? Shape.Grey(0, .6) : Brushes.Transparent, null, new Rect(0, 0, 74, 18), 9, 9); for (int i = 0; i < 5; i++) { double on = Math.Min(1, Math.Max(0, v / .2 - i)); dc.PushOpacity(.24 + .76 * on); Cat.Paw(dc, new Point(37 + (i - 2) * Step, 9 - (i % 2 == 0 ? 1.4 : -1.4)), tint, i % 2 == 0 ? -7 : -28); dc.Pop(); }
    }
    /// 點到或滑到第幾個就踩到第幾個
    void To(MouseEventArgs e) { int n = (int)Math.Floor((e.GetPosition(this).X - 37) / Step + 2.5); change((Math.Min(4, Math.Max(0, n)) + 1) * .2); }
    protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e) { e.Handled = true; CaptureMouse(); To(e); } protected override void OnMouseMove(MouseEventArgs e) { if (IsMouseCaptured) { e.Handled = true; To(e); } } protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e) { e.Handled = true; ReleaseMouseCapture(); }
}
