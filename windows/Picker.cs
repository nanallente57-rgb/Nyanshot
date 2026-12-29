using System;
using static Words;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Forms = System.Windows.Forms;

/// 框選。area：放開就拍；window：點哪個拍哪個；其他的框好還能調，下面有控制列。
/// 一開始先把整個畫面拍下來再蓋上去，所以打開的選單、正在播的影片都截得到
static class Picker {
    static Act? kind; public static bool Pointing { get; private set; } public static bool Held { get; private set; } static readonly List<Veil> veils = new List<Veil>(); static Bar bar; static Fence fence; static IntPtr was; static Shot.Pointer pointer;
    public static List<Native.Win> Windows = new List<Native.Win>(); public static Act? Now { get { return kind; } }
    /// 框好了還能調的那幾種
    public static bool Adjustable { get { return kind != null && kind != Act.area && kind != Act.window && !Pointing; } }

    public static void Begin(Act k) {
        if (kind != null) { Cancel(); return; } kind = k; Held = false; Pointing = k == Act.window; was = Native.GetForegroundWindow(); Windows = Native.Windows(); pointer = Prefs.On("cursor") ? Shot.Pointer.Now() : null;
        try { foreach (var m in Mon.All) veils.Add(new Veil(m, Shot.Area(m.Area, false))); } catch (Exception e) when (e is InvalidOperationException || e is OutOfMemoryException) { Cancel(); App.Sorry(T("err.shot"), e.Message); return; }
        foreach (var v in veils) v.Cover(); var here = Mon.Mouse; var on = veils.FirstOrDefault(v => v.Host.Id == here.Id) ?? veils[0]; on.Take(); on.View.Track();
        if (k == Act.all) { var b = new Rect(0, 0, on.Host.Area.Width, on.Host.Area.Height); on.View.Choose(Prefs.Last(on.Host) ?? new Rect(Math.Round(b.Width * .25), Math.Round(b.Height * .25), Math.Round(b.Width * .5), Math.Round(b.Height * .5))); }
    }
    public static void Cancel() { if (Timing.Running) Timing.Stop(); if (kind != null) Finish(); }
    static void Finish() {
        bool front = veils.Any(v => v.IsActive) || bar != null && bar.IsActive; if (front && was != IntPtr.Zero && Native.IsWindow(was)) Native.SetForegroundWindow(was);   // 鍵盤還給原本的程式
        kind = null; Held = Pointing = false; if (bar != null) { bar.Close(); bar = null; } foreach (var v in veils.ToList()) v.Close(); veils.Clear(); if (fence != null) { fence.Dispose(); fence = null; } if (pointer != null) { pointer.Dispose(); pointer = null; }
    }
    public static void Release() { Finish(); }

    public static void ToggleWindows() { Pointing = !Pointing; HideBar(); foreach (var v in veils) { v.View.Reset(); v.View.Track(); } }
    static void HideBar() { if (bar != null) { bar.Close(); bar = null; } }
    public static void Picked(Native.Win w, Veil v) {
        var o = v.Host.Area; var r = Rect.Intersect(w.Box, o); if (kind == Act.record || kind == Act.scroll || kind == Act.timer) { Pointing = false; v.View.Choose(Rect.Offset(r, -o.X, -o.Y)); return; }   // 這幾種把框貼齊視窗就好
        // 整個露在外面的，直接從定住的畫面裁；被蓋住的才請它自己重畫一次
        bool whole = r == w.Box; foreach (var x in Windows) { if (x.H == w.H) break; var c = Rect.Intersect(x.Box, w.Box); if (!c.IsEmpty && c.Width > 0 && c.Height > 0) { whole = false; break; } }
        r = Native.Inner(w.H, r); var ice = whole ? v.View.Frozen : null; var m = v.Host; Finish();
        try { BitmapSource i; if (ice != null) { i = Pic.Finish(Pic.Crop(ice, Rect.Offset(r, -o.X, -o.Y)), Native.Rounded(w.H) ? 8 * m.K : 0, Prefs.On("shadow"), m.K); } else i = Shot.Window(w.H); Shot.Click(); App.Give(i, m); } catch (Exception e) when (e is InvalidOperationException || e is OutOfMemoryException) { App.Sorry(T("err.shot"), e.Message); }
    }
    /// r 是那個螢幕左上角起算的像素
    public static void Picked(Rect r, Veil v) {
        if (kind == null) return; var k = kind.Value; var m = v.Host; Prefs.Remember(r, m); var at = Rect.Offset(r, m.Area.X, m.Area.Y);
        if (k == Act.scroll || k == Act.record || k == Act.timer) { Hold(at, m); if (k == Act.scroll) Scroller.Begin(at, m); else if (k == Act.record) Recorder.Begin(at, m); else Timing.Run(Math.Max(1, Prefs.Int("wait")), at, m, () => { Release(); App.Shoot(at, m); }); return; }
        var i = Pic.Crop(v.View.Frozen, r); if (pointer != null) i = Shot.With(i, at, pointer); Finish(); Shot.Click(); App.Give(i, m);
    }
    public static void Others(VeilView view) { foreach (var v in veils) if (v.View != view) v.View.Reset(); }
    /// 開始長截圖／錄影：蓋著的那一層拿掉，只留框和外面淡淡的暗，滑鼠可以操作底下的東西
    static void Hold(Rect r, Mon m) { Held = true; fence = new Fence(r, m); HideBar(); if (was != IntPtr.Zero && Native.IsWindow(was)) Native.SetForegroundWindow(was); foreach (var v in veils.ToList()) v.Close(); veils.Clear(); }
    /// 框定住之後按 Esc：倒數就取消，長截圖交給它自己決定，錄影不理
    public static void Escape() { if (Timing.Running) { Timing.Stop(); Release(); } else if (Scroller.Running) Scroller.Escape(); }

    public static void Moved(Rect? r, Veil v, bool busy) {
        if (!Adjustable || r == null) { HideBar(); return; } if (busy) { if (bar != null) bar.Visibility = Visibility.Hidden; return; }
        if (bar == null) bar = new Bar(v); bar.Put(kind.Value, r.Value, v, Press);
    }
    static void Press(string a, Size z, Veil v) {
        var view = v.View; var all = new Rect(0, 0, v.Host.Area.Width, v.Host.Area.Height);
        if (a == "close") Cancel(); else if (a == "full") { view.Choose(all); if (kind == Act.all) Picked(all, v); } else if (a == "window") { ToggleWindows(); v.Take(); } else if (a == "start") { if (view.Sel != null) Picked(view.Sel.Value, v); }
        else if (a == "size") { if (view.Sel != null) { var r = view.Sel.Value; double w = Math.Min(z.Width, all.Width), h = Math.Min(z.Height, all.Height); view.Choose(new Rect(Math.Min(r.X, all.Width - w), Math.Min(r.Y, all.Height - h), w, h)); v.Take(); } }
        else { kind = (Act)Enum.Parse(typeof(Act), a); view.Choose(view.Sel ?? all); v.Take(); }
    }
}

/// 蓋在一個螢幕上的那一層，畫的是定住的畫面
class Veil : Window {
    public readonly Mon Host; public readonly VeilView View;
    public Veil(Mon m, BitmapSource ice) {
        Host = m; View = new VeilView(this, ice); WindowStyle = WindowStyle.None; ResizeMode = ResizeMode.NoResize; ShowInTaskbar = false; ShowActivated = false; Topmost = true; Background = Brushes.Black; Title = "Nyanshot"; Content = View; UseLayoutRounding = false; WindowStartupLocation = WindowStartupLocation.Manual;
        SourceInitialized += delegate { Native.NoMenu(this); Native.Style(this, false, false); }; KeyDown += (s, e) => View.Press(e); KeyUp += (s, e) => { if (e.Key == Key.Space) View.Space = false; }; InputMethod.SetIsInputMethodEnabled(this, false);
    }
    /// 移到那個螢幕時 Windows 會照它的縮放比例改一次大小，所以放兩次
    public void Cover() { Native.Cloak(this, true); Native.Place(this, Host.Area); Show(); Native.Place(this, Host.Area); View.Fit(); UpdateLayout(); Dispatcher.Invoke(new Action(() => { }), DispatcherPriority.Render); Native.Raise(this); Native.Cloak(this, false); }
    protected override void OnDpiChanged(DpiScale a, DpiScale b) { base.OnDpiChanged(a, b); View.Fit(); }
    public void Take() { Activate(); Native.SetForegroundWindow(Native.Handle(this)); Keyboard.Focus(View); }
}

class VeilView : Grid {
    readonly Veil veil; readonly Sheet top; public readonly BitmapSource Frozen; public Rect? Sel { get; private set; } public bool Space; Native.Win hot; bool dragged; Point last, from; Rect was; int grab = None; const int None = -1, Draw = 8, Move = 9;   // 0–7 是八個點
    double K { get { return veil.Host.K; } } double Wide { get { return veil.Host.Area.Width; } } double High { get { return veil.Host.Area.Height; } }
    class Sheet : FrameworkElement { public Action<DrawingContext> Paint; protected override void OnRender(DrawingContext dc) { Paint(dc); } }
    public VeilView(Veil v, BitmapSource ice) {
        veil = v; Frozen = ice; Focusable = true; FocusVisualStyle = null; Width = Wide; Height = High; HorizontalAlignment = HorizontalAlignment.Left; VerticalAlignment = VerticalAlignment.Top; var i = new Image { Source = ice, Width = Wide, Height = High, Stretch = System.Windows.Media.Stretch.Fill }; RenderOptions.SetBitmapScalingMode(i, BitmapScalingMode.NearestNeighbor); Children.Add(i); top = new Sheet { Paint = Paint }; Children.Add(top); Cursor = Cursors.Cross;
    }
    /// 裡面一律用像素當單位
    public void Fit() { var s = PresentationSource.FromVisual(veil); double k = s == null ? K : s.CompositionTarget.TransformToDevice.M11; LayoutTransform = new ScaleTransform(1 / k, 1 / k); }
    public void Reset() { Sel = null; grab = None; hot = null; Space = false; top.InvalidateVisual(); }

    static readonly Brush dim = Shape.Grey(0, .4), faint = Shape.Grey(0, .06), glow = Shape.Fill("#47FF7A59"), back = Shape.Grey(.1, .82), shadow = Shape.Grey(0, .35);
    void Paint(DrawingContext dc) {
        var all = new Rect(0, 0, Wide, High); dc.DrawRectangle(Sel == null ? faint : Brushes.Transparent, null, all);
        if (Sel == null) { if (hot != null) dc.DrawRoundedRectangle(glow, new Pen(Shape.Coral, 2 * K), Flat(hot.Box), 8 * K, 8 * K); return; } var r = Sel.Value;
        dc.DrawRectangle(dim, null, new Rect(0, 0, Wide, r.Top)); dc.DrawRectangle(dim, null, new Rect(0, r.Bottom, Wide, High - r.Bottom)); dc.DrawRectangle(dim, null, new Rect(0, r.Top, r.Left, r.Height)); dc.DrawRectangle(dim, null, new Rect(r.Right, r.Top, Wide - r.Right, r.Height));
        double one = Math.Max(1, Math.Round(K)); var o = r; o.Inflate(one / 2, one / 2); dc.DrawRectangle(null, new Pen(shadow, one * 3), o); dc.DrawRectangle(null, new Pen(Brushes.White, one), o); if (Picker.Adjustable) foreach (var p in Knobs(r)) dc.DrawEllipse(Brushes.White, new Pen(shadow, .6 * K), p, 4.5 * K, 4.5 * K);
        if (grab != None) {
            var t = new FormattedText((int)r.Width + " × " + (int)r.Height, System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface("Segoe UI"), 11.5 * K, Brushes.White, 1); double w = t.Width + 14 * K, h = 21 * K, x = Math.Min(last.X + 12 * K, Wide - w - 4), y = Math.Min(last.Y + 14 * K, High - h - 4); dc.DrawRoundedRectangle(back, null, new Rect(x, y, w, h), 5 * K, 5 * K); dc.DrawText(t, new Point(x + 7 * K, y + (h - t.Height) / 2));
        }
    }
    Rect Flat(Rect r) { return Rect.Offset(r, -veil.Host.Area.X, -veil.Host.Area.Y); }
    /// 左上起順時針
    static Point[] Knobs(Rect r) { double x = r.X + r.Width / 2, y = r.Y + r.Height / 2; return new[] { r.TopLeft, new Point(x, r.Top), r.TopRight, new Point(r.Right, y), r.BottomRight, new Point(x, r.Bottom), r.BottomLeft, new Point(r.Left, y) }; }
    /// 拖第 i 個點之後的框
    public static Rect Stretch(Rect r, int i, Point p) { Point a = r.TopLeft, b = r.BottomRight; if (i == 0 || i == 6 || i == 7) a.X = p.X; if (i >= 2 && i <= 4) b.X = p.X; if (i <= 2) a.Y = p.Y; if (i >= 4 && i <= 6) b.Y = p.Y; return new Rect(a, b); }

    /// 直接給一個框（上次的區域、整個視窗、輸入的大小）
    public void Choose(Rect r) { hot = null; Picker.Others(this); Set(r); Picker.Moved(Sel, veil, false); }
    void Set(Rect r) { r = new Rect(new Point(Math.Round(r.Left), Math.Round(r.Top)), new Point(Math.Round(r.Right), Math.Round(r.Bottom))); r.Intersect(new Rect(0, 0, Wide, High)); if (r.IsEmpty) return; Sel = new Rect(Math.Min(r.X, Wide - 1), Math.Min(r.Y, High - 1), Math.Max(1, r.Width), Math.Max(1, r.Height)); top.InvalidateVisual(); }

    // 滑鼠
    /// 右邊、下面的邊界也要框得到，所以最後一個像素算到底
    Point At(MouseEventArgs e) { var p = e.GetPosition(this); return new Point(p.X >= Wide - 1.01 && grab != Move ? Wide : Math.Max(0, Math.Min(p.X, Wide)), p.Y >= High - 1.01 && grab != Move ? High : Math.Max(0, Math.Min(p.Y, High))); }
    int Knob(Point p) { if (Sel == null) return None; int best = None; double d = 10 * K; var l = Knobs(Sel.Value); for (int i = 0; i < 8; i++) if ((l[i] - p).Length < d) { best = i; d = (l[i] - p).Length; } return best; }
    void Hover(Point p) { Native.Win w = null; if (Sel == null && (Picker.Pointing || Picker.Adjustable)) { var q = new Point(p.X + veil.Host.Area.X, p.Y + veil.Host.Area.Y); w = Picker.Windows.FirstOrDefault(x => x.Box.Contains(q)); } if (w != hot) { hot = w; top.InvalidateVisual(); } }
    public void Track() { var c = Native.Cursor(); if (!veil.Host.Area.Contains(c)) { hot = null; return; } var p = new Point(c.X - veil.Host.Area.X, c.Y - veil.Host.Area.Y); Hover(p); Aim(p); }
    void Aim(Point p) {
        var c = Cursors.Cross; if (Picker.Pointing) c = Cursors.Hand; else if (Picker.Adjustable && Sel != null) { int k = Knob(p); if (k != None) c = new[] { Cursors.SizeNWSE, Cursors.SizeNS, Cursors.SizeNESW, Cursors.SizeWE }[k % 4]; else if (Sel.Value.Contains(p)) c = Cursors.SizeAll; } if (Cursor != c) Cursor = c;
    }
    protected override void OnMouseLeave(MouseEventArgs e) { if (hot != null && !IsMouseCaptured) { hot = null; top.InvalidateVisual(); } }
    protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e) {
        var p = At(e); last = p; dragged = false; e.Handled = true; if (!veil.IsActive) veil.Take(); if (Picker.Pointing) { Hover(p); if (hot != null) Picker.Picked(hot, veil); return; }
        grab = Draw; from = p; if (Picker.Adjustable && Sel != null) { was = Sel.Value; int k = Knob(p); if (k != None) grab = k; else if (was.Contains(p)) grab = Move; } CaptureMouse();
    }
    protected override void OnMouseMove(MouseEventArgs e) {
        var p = At(e); if (grab == None) { if (!veil.IsActive && !veil.OwnedWindows.Cast<Window>().Any(w => w.IsActive)) veil.Take(); Hover(p); Aim(p); return; } if (!IsMouseCaptured || !dragged && grab == Draw && (p - from).Length < 3 * K) return;   // 手抖不算拖
        dragged = true; Picker.Others(this);
        if (grab == Draw) {
            if (Space) from += p - last; var d = p - from; if (Native.Shift) { double m = Math.Max(Math.Abs(d.X), Math.Abs(d.Y)); d = new Vector(d.X < 0 ? -m : m, d.Y < 0 ? -m : m); } hot = null; last = p; Set(new Rect(Native.Alt ? from - d : from, from + d));   // 按住空白鍵：整個框跟著走
        } else if (grab == Move) { last = p; var d = p - from; Set(new Rect(Math.Max(0, Math.Min(was.X + d.X, Wide - was.Width)), Math.Max(0, Math.Min(was.Y + d.Y, High - was.Height)), was.Width, was.Height)); } else { last = p; Set(Stretch(was, grab, p)); }
        Picker.Moved(Sel, veil, true);
    }
    protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e) {
        if (grab == None) return; int g = grab; grab = None; ReleaseMouseCapture(); var p = At(e);
        if (g == Draw && (!dragged || Sel == null || Sel.Value.Width < 4 || Sel.Value.Height < 4)) { if (dragged || Sel == null) { Sel = null; top.InvalidateVisual(); Hover(p); } if (Picker.Adjustable && Sel == null && hot != null) Picker.Picked(hot, veil); return; }   // 點一下＝整個視窗
        top.InvalidateVisual(); Aim(p); if (Picker.Adjustable) Picker.Moved(Sel, veil, false); else if (Sel != null) Picker.Picked(Sel.Value, veil);
    }
    protected override void OnLostMouseCapture(MouseEventArgs e) { if (grab != None) { grab = None; top.InvalidateVisual(); if (Picker.Adjustable) Picker.Moved(Sel, veil, false); else { Sel = null; } } }
    protected override void OnMouseRightButtonDown(MouseButtonEventArgs e) { e.Handled = true; Picker.Cancel(); }

    public void Press(KeyEventArgs e) {
        var k = e.Key == Key.System ? e.SystemKey : e.Key == Key.ImeProcessed ? e.ImeProcessedKey : e.Key; e.Handled = true;
        if (k == Key.Escape) { if (Picker.Pointing && Picker.Now != Act.window) Picker.ToggleWindows(); else Picker.Cancel(); }
        else if (k == Key.Space) { if (grab != None) Space = true; else if (!e.IsRepeat && (Picker.Now == Act.area || Picker.Now == Act.window)) Picker.ToggleWindows(); }
        else if (k == Key.Enter) { if (Picker.Adjustable && Sel != null) Picker.Picked(Sel.Value, veil); }
        else if (k >= Key.Left && k <= Key.Down && Picker.Adjustable && Sel != null) { double n = Native.Shift ? 10 : 1; var d = k == Key.Left ? new Vector(-n, 0) : k == Key.Right ? new Vector(n, 0) : k == Key.Up ? new Vector(0, -n) : new Vector(0, n); var r = Sel.Value; Choose(Native.Alt ? new Rect(r.X, r.Y, Math.Max(8, r.Width + d.X), Math.Max(8, r.Height + d.Y)) : new Rect(Math.Max(0, Math.Min(r.X + d.X, Wide - r.Width)), Math.Max(0, Math.Min(r.Y + d.Y, High - r.Height)), r.Width, r.Height)); }
        else e.Handled = false;
    }
}

/// 框底下的控制列
class Bar : Hud {
    Action<string, Size, Veil> go; Act kind; Rect rect; Veil veil; TextBox w, h; bool shown;
    public Bar(Veil v) { Owner = v; Seen = false; Focusable = true; SourceInitialized += delegate { Native.Style(this, false, false); }; }
    void Go(string a) { go(a, Size.Empty, veil); }
    public void Put(Act k, Rect r, Veil v, Action<string, Size, Veil> f) {
        go = f; veil = v; if (Owner != v) Owner = v; bool same = shown && k == kind; kind = k; rect = Rect.Offset(r, v.Host.Area.X, v.Host.Area.Y); if (!same) Fill(); w.Text = (int)r.Width + ""; h.Text = (int)r.Height + "";
        if (!shown) { shown = true; Appear(v.Host, z => Under(rect, v.Host, z)); } else { Visibility = Visibility.Visible; Settle(z => Under(rect, v.Host, z)); }
    }
    void Fill() {
        Line.Children.Clear(); Action<UIElement> add = e => Line.Children.Add(e); Action<string, string, string> to = (icon, name, act) => add(Button(icon, T(name), () => Go(act))); add(Button("close", T("close"), () => Go("close"), false, Pale)); add(Split());
        if (kind == Act.record) {
            to("screen", "hud.full", "full"); to("window", "hud.window", "window"); add(Hud.Split()); foreach (var x in new[] { new[] { "mic", "hud.mic", "mic" }, new[] { "speaker", "hud.audio", "audio" }, new[] { "pointer", "hud.pointer", "recCursor" }, new[] { "clicks", "hud.clicks", "clicks" } }) { var y = x; bool on = Prefs.On(x[2]) && (x[2] != "clicks" || Prefs.On("recCursor")); add(Button(x[0], T(x[1]), () => { Prefs.Set(y[2], !on); if (y[2] == "clicks" && !on) Prefs.Set("recCursor", true); Again(); }, on)); }
            add(Hud.Split()); Sizes(); add(Hud.Split()); add(Big("GIF", null, () => { Prefs.Set("gif", true); Go("start"); }, false)); var b = Big(T("hud.record"), "record", () => { Prefs.Set("gif", false); Go("start"); }); b.Margin = new Thickness(6, 0, 0, 0); add(b);
        } else if (kind == Act.scroll) { var t = Look.Text(T("hud.frame"), 12, Pale); t.Margin = new Thickness(6, 0, 6, 0); add(t); Sizes(); add(Hud.Split()); add(Big(T("hud.start"), null, () => Go("start"))); }
        else if (kind == Act.timer) { foreach (int n in new[] { 3, 5, 10 }) { int s = n; bool on = Prefs.Int("wait") == n; var t = Look.Text(T("hud.seconds", n), 12.5, on ? Shape.Coral : White); t.Margin = new Thickness(10, 6, 10, 7); add(new Pick(t, null, () => { Prefs.Set("wait", s); Again(); }, 7, on ? Shape.Grey(1, .15) : null, Over) { VerticalAlignment = VerticalAlignment.Center, Focusable = false }); } add(Hud.Split()); Sizes(); add(Hud.Split()); add(Big(T("hud.startTimer"), "timer", () => Go("start"))); }
        else { to("screen", "hud.full", "full"); to("window", "hud.window", "window"); to("scroll", "hud.scroll", "scroll"); to("timer", "hud.timer", "timer"); to("record", "hud.record", "record"); add(Hud.Split()); Sizes(); add(Hud.Split()); add(Big(T("hud.shoot"), "camera", () => Go("start"))); }
    }
    void Again() { string a = w.Text, b = h.Text; Fill(); w.Text = a; h.Text = b; Settle(z => Under(rect, veil.Host, z)); }
    void Sizes() { w = Box(); h = Box(); Line.Children.Add(w); var x = Look.Text("×", 12, Shape.Grey(1, .5)); x.Margin = new Thickness(4, 0, 4, 0); Line.Children.Add(x); Line.Children.Add(h); }
    TextBox Box() {
        var b = new TextBox { Width = 46, Height = 26, Background = Shape.Grey(1, .12), Foreground = White, CaretBrush = White, BorderThickness = new Thickness(0), TextAlignment = TextAlignment.Center, VerticalContentAlignment = VerticalAlignment.Center, FontSize = 12.5, VerticalAlignment = VerticalAlignment.Center }; InputMethod.SetIsInputMethodEnabled(b, false); b.GotKeyboardFocus += delegate { b.SelectAll(); };
        b.PreviewMouseLeftButtonDown += (s, e) => { if (!b.IsKeyboardFocused) { Activate(); Native.SetForegroundWindow(Native.Handle(this)); Keyboard.Focus(b); e.Handled = true; } };
        b.KeyDown += (s, e) => { if (e.Key != Key.Enter) return; e.Handled = true; double x, y; if (double.TryParse(w.Text, out x) && double.TryParse(h.Text, out y) && x > 7 && y > 7) go("size", new Size(Math.Round(x), Math.Round(y)), veil); else { w.Text = (int)rect.Width + ""; h.Text = (int)rect.Height + ""; } }; return b;
    }
}

/// 長截圖、錄影、倒數時留在畫面上的框：外面淡淡的暗、一圈白線。滑鼠穿得過去，也拍不到
sealed class Fence : IDisposable {
    class Pane : Forms.Form {
        public Pane(Rect area, System.Drawing.Color c, double alpha, System.Drawing.Region g) { AutoScaleMode = Forms.AutoScaleMode.None; FormBorderStyle = Forms.FormBorderStyle.None; ShowInTaskbar = false; StartPosition = Forms.FormStartPosition.Manual; BackColor = c; Opacity = alpha; Text = "Nyanshot"; Bounds = new System.Drawing.Rectangle((int)area.X, (int)area.Y, (int)area.Width, (int)area.Height); Region = g; }
        protected override bool ShowWithoutActivation { get { return true; } }
        protected override Forms.CreateParams CreateParams { get { var p = base.CreateParams; p.ExStyle |= 0x080000A8; return p; } }   // 不搶鍵盤、不進 Alt+Tab、最上層、滑鼠穿過去
    }
    readonly List<Pane> panes = new List<Pane>();
    public Fence(Rect r, Mon m) {
        var a = m.Area; Func<Rect, System.Drawing.Rectangle> box = q => new System.Drawing.Rectangle((int)(q.X - a.X), (int)(q.Y - a.Y), (int)q.Width, (int)q.Height); int n = (int)Math.Max(2, Math.Round(2 * m.K)); var ring = r; ring.Inflate(n, n);
        var dim = new System.Drawing.Region(box(a)); dim.Exclude(box(ring)); var edge = new System.Drawing.Region(box(ring)); edge.Exclude(box(r)); foreach (var p in new[] { new Pane(a, System.Drawing.Color.Black, .22, dim), new Pane(a, System.Drawing.Color.White, .95, edge) }) { panes.Add(p); p.Show(); p.Bounds = new System.Drawing.Rectangle((int)a.X, (int)a.Y, (int)a.Width, (int)a.Height); Native.Unseen(p.Handle); Native.Ghosts.Add(p.Handle); }
    }
    public void Dispose() { foreach (var p in panes) { Native.Ghosts.Remove(p.Handle); p.Close(); p.Dispose(); } panes.Clear(); }
}

/// 倒數的貓頭，在框的正中間；最後一秒眨一下眼
class Timing : Ghost {
    static Timing now; public static bool Running { get { return now != null; } } readonly DispatcherTimer tick = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) }; int left; readonly Face face = new Face();
    Timing() { Through = true; Content = face; }
    public static void Run(int n, Rect r, Mon m, Action done) {
        Stop(); var t = now = new Timing { left = n }; t.face.Show_(n); t.Appear(m, z => new Point(r.X + (r.Width - z.Width) / 2, r.Y + (r.Height - z.Height) / 2)); App.Keys.Esc(Picker.Escape);
        t.tick.Tick += delegate { t.left--; if (t.left > 0) { t.face.Show_(t.left); return; } t.tick.Stop(); t.face.Show_(0); t.Dispatcher.Invoke(new Action(() => { }), DispatcherPriority.Render); App.Later(.18, () => { if (now != t) return; Stop(); done(); }); }; t.tick.Start();
    }
    public static void Stop() { if (now == null) return; var t = now; now = null; t.tick.Stop(); t.Close(); App.Keys.Esc(null); }
    class Face : FrameworkElement {
        int n; public Face() { Width = 128; Height = 120; } public void Show_(int k) { n = k; InvalidateVisual(); }
        static readonly Geometry wink = Shape.Parse("M67,59 C70,52 80,52 83,59");
        protected override void OnRender(DrawingContext dc) {
            dc.PushTransform(new TranslateTransform(8, 8)); dc.DrawGeometry(Shape.Coral, new Pen(Brushes.White, 5), Shape.Sticker);
            if (n > 0) { var t = new FormattedText(n + "", System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(new FontFamily("Segoe UI"), FontStyles.Normal, FontWeights.Bold, FontStretches.Normal), 48, Brushes.White, 1); dc.DrawText(t, new Point(56 - t.Width / 2, 59 - t.Height / 2)); } else { dc.DrawEllipse(Brushes.White, null, new Point(37.5, 57), 7.5, 7.5); dc.DrawGeometry(null, Shape.Line(Brushes.White, 7), wink); }
            dc.Pop();
        }
    }
}
