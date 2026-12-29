using System;
using static Words;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;

/// 標註視窗：上面工具、中間圖、下面縮放／拖出去／複製／儲存
class Editor : Window {
    public static readonly List<Editor> All = new List<Editor>(); public readonly Item Item; public readonly BitmapSource Base; public readonly double K; public readonly Rect Full; readonly Board board; readonly ScrollViewer scroll = new ScrollViewer { HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Focusable = false }; readonly DockPanel bar = new DockPanel { Height = 48, LastChildFill = true }, foot = new DockPanel { Height = 50, LastChildFill = true }; bool done, quiet; Page first;
    public class Page { public List<Mark> Marks = new List<Mark>(); public Rect? Crop; public bool Same(Page o) { return Crop == o.Crop && Marks.Count == o.Marks.Count && Marks.Zip(o.Marks, (a, b) => a.Same(b)).All(x => x); } }
    readonly List<Page> past = new List<Page>(), next = new List<Page>(); Page now; Tool tool; Color ink; int size; bool fill; Guid? chosen; double zoom = 1;

    public static void Open(Item t) { if (t.Image == null && t.Base == null) return; var e = new Editor(t); All.Add(e); e.Begin(); }
    Editor(Item t) {
        Item = t; Base = t.Base ?? t.Image; K = t.K; Full = new Rect(0, 0, Base.PixelWidth / K, Base.PixelHeight / K); now = first = new Page { Marks = t.Marks.ToList(), Crop = t.Crop }; if (!Enum.TryParse(Prefs.Text("tool"), out tool) || tool == Tool.pick || tool == Tool.crop) tool = Tool.box; int n = Prefs.Int("markColor"); ink = Mark.Colors[n >= 0 && n < Mark.Colors.Length ? n : 0]; size = Math.Min(4, Math.Max(0, Prefs.Int("markSize"))); fill = Prefs.On("markFill");
        Look.Refresh(); Title = T("annotate"); FontFamily = Words.Font; FontSize = 13; UseLayoutRounding = true; Background = Look.Back; MinWidth = 720; MinHeight = 400; Icon = Badge.Image(64); WindowStartupLocation = WindowStartupLocation.Manual; board = new Board(this); scroll.Content = board; scroll.Background = Shape.Grey(Look.Dark ? .13 : .87, 1);
        var d = new DockPanel { LastChildFill = true }; var top = new Border { Child = bar, BorderBrush = Look.Rule, BorderThickness = new Thickness(0, 0, 0, 1), Padding = new Thickness(10, 0, 10, 0) }; DockPanel.SetDock(top, Dock.Top); d.Children.Add(top); var low = new Border { Child = foot, BorderBrush = Look.Rule, BorderThickness = new Thickness(0, 1, 0, 0), Padding = new Thickness(12, 0, 12, 0) }; DockPanel.SetDock(low, Dock.Bottom); d.Children.Add(low); d.Children.Add(scroll); Content = d; Bars();
        SourceInitialized += delegate { Native.DarkTitle(this, Look.Dark); }; PreviewKeyDown += Keyed; scroll.PreviewMouseWheel += Wheeled; Closing += delegate { if (!done) { Commit(); Shelf.Add(Item); } }; Closed += delegate { All.Remove(this); };   // 關掉視窗＝回到角落的卡片，畫的東西都還在
    }
    void Begin() {
        var m = Item.Home; double s = m.K, w = Math.Min(Math.Max(View.Width + 64, 900), m.Work.Width / s * .92) * s, h = Math.Min(Math.Max(View.Height + 98 + 48 + 32, 460), m.Work.Height / s * .92) * s; Native.Cloak(this, true); Native.Move(this, m.Work.X + 8, m.Work.Y + 8); Show(); var r = new Rect(m.Work.X + (m.Work.Width - w) / 2, m.Work.Y + (m.Work.Height - h) / 2, w, h); Native.Place(this, r); UpdateLayout(); Fit(); Native.Cloak(this, false); Activate(); Native.SetForegroundWindow(Native.Handle(this)); board.Focus();
    }
    public void Speak() { Title = T("annotate"); FontFamily = Words.Font; Bars(); }

    // 狀態

    public Page Now { get { return now; } } public Tool Tool { get { return tool; } } public Color Ink { get { return ink; } } public int Thick { get { return size; } } public bool Solid { get { return fill; } } public double Zoom { get { return zoom; } }
    public Mark Chosen { get { return now.Marks.FirstOrDefault(m => m.Id == chosen); } }
    public Rect View { get { return tool == Tool.crop ? Full : now.Crop ?? Full; } }
    public void Keep() { past.Add(now); next.Clear(); if (past.Count > 60) past.RemoveAt(0); }
    public void Turn(Page p) { bool crop = p.Crop != now.Crop; now = p; if (crop && tool != Tool.crop) { board.Fit(); Fit(); } board.Redraw(); Bars(); }
    /// 換掉、加上或拿掉一個標註
    public void Put(Mark m, Guid? gone = null) { var l = now.Marks.ToList(); if (gone != null) l.RemoveAll(x => x.Id == gone); if (m != null) { int i = l.FindIndex(x => x.Id == m.Id); if (i >= 0) l[i] = m; else l.Add(m); } Turn(new Page { Marks = l, Crop = now.Crop }); }
    public void Cut(Rect? r) { if (r == now.Crop) return; Keep(); now = new Page { Marks = now.Marks, Crop = r }; }
    void Undo() { board.EndText(); if (past.Count == 0) return; var p = past[past.Count - 1]; past.RemoveAt(past.Count - 1); next.Add(now); chosen = null; Turn(p); }
    void Redo() { board.EndText(); if (next.Count == 0) return; var p = next[next.Count - 1]; next.RemoveAt(next.Count - 1); past.Add(now); chosen = null; Turn(p); }
    public void Use(Tool t) { if (t == tool) return; board.EndText(); var o = tool; tool = t; if (t != Tool.pick) chosen = null; if (t != Tool.crop && t != Tool.pick) Prefs.Set("tool", t.ToString()); if (t == Tool.crop) { board.StartCrop(); Fit(); } else if (o == Tool.crop) { board.ApplyCrop(); board.Fit(); Fit(); } board.Redraw(); Bars(); }
    /// 選到一個標註時，工具列顯示它的樣子
    public void Choose(Mark m) { quiet = true; if (m != null) { ink = m.Color; if (m.Tool != Tool.marker) size = m.Size; if (Mark.Fills(m.Tool)) fill = m.Fill; } quiet = false; chosen = m == null ? (Guid?)null : m.Id; board.Redraw(); Bars(); }
    /// 換顏色粗細時，選著的那個跟著換
    void Touch(Action<Mark> f) { var c = Chosen; if (!quiet && c != null) { var m = c.With(f); if (!m.Same(c)) { Keep(); Put(m); } } board.Restyle(); Bars(); }
    void SetInk(Color c) { ink = c; Touch(m => m.Color = c); } void SetSize(int n) { size = n; Prefs.Set("markSize", n); Touch(m => m.Size = n); } void SetFill(bool y) { fill = y; Prefs.Set("markFill", y); Touch(m => { if (Mark.Fills(m.Tool)) m.Fill = y; }); }
    void Delete() { var c = Chosen; if (c == null) return; Keep(); chosen = null; Put(null, c.Id); }

    /// 把標註寫回那張截圖
    void Commit() { board.EndText(); if (tool == Tool.crop) Use(Tool.pick); if (now.Same(first)) return; first = now; Item.Base = Base; Item.Marks = now.Marks.ToList(); Item.Crop = now.Crop; Item.Put(Mark.Bake(Base, K, now.Marks, now.Crop)); }
    void Done() { done = true; Close(); }
    void Do(string a) {
        if (a == "copy") { Commit(); if (Item.Copy()) Done(); } else if (a == "save") { Commit(); if (Item.Save() != null) Done(); } else if (a == "saveAs") { Commit(); if (Item.SaveAs()) Done(); } else if (a == "pin") { Commit(); var b = Native.Box(this); Pin.Show_(Item.Image, K, Mon.At(new Point(b.X + b.Width / 2, b.Y + b.Height / 2)), Item.Cat); Done(); }
        else if (a == "bigger") Scale(zoom * 1.25); else if (a == "smaller") Scale(zoom / 1.25); else if (a == "actual") Scale(1); else if (a == "fit") Fit();
    }

    // 縮放

    /// 圖比視窗大就縮到剛好；很長的長截圖只對齊寬度，從頭看
    void Fit() { UpdateLayout(); var z = View.Size; double w = Math.Max(50, scroll.ActualWidth - 40), h = Math.Max(50, scroll.ActualHeight - 32), a = w / z.Width, b = h / z.Height; bool lng = z.Height / z.Width > 2.5; Scale(Math.Min(1, lng ? Math.Max(Math.Min(1, (w - 14) / z.Width), b) : Math.Min(a, b))); if (lng && tool != Tool.crop) { UpdateLayout(); scroll.ScrollToTop(); } }
    void Scale(double z, Point? at = null) {
        z = Math.Min(8, Math.Max(.05, z)); var p = at ?? new Point(scroll.ViewportWidth / 2, scroll.ViewportHeight / 2); var on = scroll.TranslatePoint(p, board); double o = zoom; zoom = z; board.Fit(); board.Redraw(); if (o != z) { UpdateLayout(); var q = board.TranslatePoint(new Point(on.X * z / o, on.Y * z / o), scroll); scroll.ScrollToHorizontalOffset(scroll.HorizontalOffset + q.X - p.X); scroll.ScrollToVerticalOffset(scroll.VerticalOffset + q.Y - p.Y); } Foot();
    }
    void Wheeled(object o, MouseWheelEventArgs e) { var k = Keyboard.Modifiers; if ((k & ModifierKeys.Control) != 0) { e.Handled = true; Scale(zoom * Math.Pow(1.0015, e.Delta), e.GetPosition(scroll)); } else if ((k & ModifierKeys.Shift) != 0) { e.Handled = true; scroll.ScrollToHorizontalOffset(scroll.HorizontalOffset - e.Delta / 2.0); } }

    void Keyed(object o, KeyEventArgs e) {
        var k = e.Key == Key.ImeProcessed ? e.ImeProcessedKey : e.Key; bool c = (Keyboard.Modifiers & ModifierKeys.Control) != 0, s = (Keyboard.Modifiers & ModifierKeys.Shift) != 0, a = (Keyboard.Modifiers & ModifierKeys.Alt) != 0; bool typing = board.Typing; e.Handled = true;
        if (typing) { if (e.Key == Key.Escape || c && e.Key == Key.Enter) board.EndText(); else if (c && k == Key.S) Do(s ? "saveAs" : "save"); else e.Handled = false; return; }
        if (c) { if (k == Key.Z) { if (s) Redo(); else Undo(); } else if (k == Key.Y) Redo(); else if (k == Key.C) Do("copy"); else if (k == Key.S) Do(s ? "saveAs" : "save"); else if (k == Key.W) Close(); else if (k == Key.D) board.Twin(); else if (k == Key.OemPlus || k == Key.Add) Do("bigger"); else if (k == Key.OemMinus || k == Key.Subtract) Do("smaller"); else if (k == Key.D1 || k == Key.NumPad1) Do("actual"); else if (k == Key.D0 || k == Key.NumPad0) Do("fit"); else e.Handled = false; return; }
        if (a) { e.Handled = false; return; } if (k == Key.Delete || k == Key.Back) Delete(); else if (k == Key.Escape) { if (tool == Tool.crop) { board.CancelCrop(); Use(Tool.pick); } else if (chosen != null) Choose(null); else Close(); } else if (k == Key.Enter && tool == Tool.crop) Use(Tool.pick);
        else if (k >= Key.Left && k <= Key.Down && Chosen != null) { double n = s ? 10 : 1; if (!e.IsRepeat) Keep(); Put(Chosen.With(m => m.Shift(k == Key.Left ? new Vector(-n, 0) : k == Key.Right ? new Vector(n, 0) : k == Key.Up ? new Vector(0, -n) : new Vector(0, n)))); }
        else if (k == Key.F) { Choose(null); SetFill(true); Use(Tool.box); } else if (k == Key.Oem3) SetSize(Math.Min(4, size + 1)); else if (k == Key.OemPlus || k == Key.Add) SetSize(Math.Max(0, size - 1));
        else { int i = k >= Key.A && k <= Key.Z ? Mark.Keys.IndexOf((char)('A' + (k - Key.A))) : -1; if (i < 0) { e.Handled = false; return; } var t = (Tool)i; if (t == Tool.box && (tool != Tool.box || fill)) { Choose(null); SetFill(false); } Use(t); }
    }

    // 上下兩排

    static Pick Cell(UIElement c, double w, string name, Action a, Brush back = null) { return new Pick(new Border { Width = w, Height = 30, Child = c }, name, a, 8, back, back) { Focusable = false, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 1, 0) }; }
    static Glyph Icon_(string n, Brush b, double s = 20, bool solid = false) { return new Glyph(n, s, b, 1.7, solid) { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center }; }
    static UIElement Dot(Color c, double d) { return new System.Windows.Shapes.Ellipse { Width = d, Height = d, Fill = Shape.Fill(c), Stroke = Look.Rule, StrokeThickness = 1.2, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center }; }
    void Bars() {
        bar.Children.Clear(); var right = new StackPanel { Orientation = Orientation.Horizontal }; DockPanel.SetDock(right, Dock.Right); bar.Children.Add(right); var mid = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center }; bar.Children.Add(mid);
        foreach (Tool t in Enum.GetValues(typeof(Tool))) { var x = t; if (t == Tool.box) mid.Children.Add(new Border { Width = 1, Height = 18, Background = Look.Rule, Margin = new Thickness(6, 0, 6, 0) }); bool on = tool == t; mid.Children.Add(Cell(Icon_("tool." + t, on ? Brushes.White : Look.Ink), 32, T("tool." + t) + T("paren", Mark.Key(t)), () => { if (x == Tool.box) board.Focus(); Use(x); }, on ? Shape.Coral : null)); }
        Pick ink_ = null; ink_ = Cell(Dot(ink, 18), 30, T("ed.color"), () => Palette(ink_)); right.Children.Add(ink_);
        for (int i = 0; i < 5; i++) { int n = i; double d = 4.5 + i * 2.7; right.Children.Add(Cell(new System.Windows.Shapes.Ellipse { Width = d, Height = d, Fill = size == i ? Shape.Coral : Look.Soft, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center }, 21, T("ed.size"), () => SetSize(n))); }
        right.Children.Add(Cell(Icon_("fill", fill ? Shape.Coral : Look.Ink, 20, fill), 30, T("ed.fillTip"), () => SetFill(!fill))); right.Children.Add(new Border { Width = 1, Height = 18, Background = Look.Rule, Margin = new Thickness(6, 0, 6, 0) });
        var u = Cell(Icon_("undo", Look.Ink), 30, T("undo"), Undo); u.IsEnabled = past.Count > 0; right.Children.Add(u); var r = Cell(Icon_("redo", Look.Ink), 30, T("redo"), Redo); r.IsEnabled = next.Count > 0; right.Children.Add(r); Foot();
    }
    void Palette(UIElement at) {
        var p = new Popup { PlacementTarget = at, Placement = PlacementMode.Bottom, StaysOpen = false, AllowsTransparency = true, PopupAnimation = PopupAnimation.Fade }; var g = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(6) }; for (int i = 0; i < Mark.Colors.Length; i++) { int n = i; g.Children.Add(Cell(Dot(Mark.Colors[i], 22), 32, null, () => { p.IsOpen = false; Prefs.Set("markColor", n); SetInk(Mark.Colors[n]); })); }
        var rainbow = new LinearGradientBrush(); for (int i = 0; i <= 6; i++) rainbow.GradientStops.Add(new GradientStop(Mark.Colors[i % 5], i / 6.0)); g.Children.Add(Cell(new System.Windows.Shapes.Ellipse { Width = 22, Height = 22, Fill = rainbow, Stroke = Look.Rule, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center }, 32, T("ed.color"), () => { p.IsOpen = false; using (var d = new System.Windows.Forms.ColorDialog { FullOpen = true, Color = System.Drawing.Color.FromArgb(ink.R, ink.G, ink.B) }) if (d.ShowDialog() == System.Windows.Forms.DialogResult.OK) SetInk(Color.FromRgb(d.Color.R, d.Color.G, d.Color.B)); }));
        p.Child = new Border { Background = Look.Card, CornerRadius = new CornerRadius(10), BorderBrush = Look.Rule, BorderThickness = new Thickness(1), Margin = new Thickness(8), Child = g, Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 10, ShadowDepth = 2, Opacity = .25 } }; p.IsOpen = true;
    }
    static Pick Button(string s, string tip, Action a, bool coral = false) { var t = Look.Text(s, 13, coral ? Brushes.White : Look.Ink, coral); t.Margin = new Thickness(15, 0, 15, 1); var b = new Pick(new Border { Height = 30, Child = t }, s, a, 7, coral ? Shape.Coral : Look.Hot, coral ? Hud.CoralHot : Look.Rule) { Focusable = false, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(8, 0, 0, 0) }; b.ToolTip = tip; return b; }
    void Foot() {
        foot.Children.Clear(); var left = new StackPanel { Orientation = Orientation.Horizontal }; DockPanel.SetDock(left, Dock.Left); foot.Children.Add(left); var right = new StackPanel { Orientation = Orientation.Horizontal }; DockPanel.SetDock(right, Dock.Right); foot.Children.Add(right); var pc = Look.Text(Math.Round(zoom * 100) + "%", 12.5, Look.Ink); pc.HorizontalAlignment = HorizontalAlignment.Center;
        left.Children.Add(Cell(pc, 54, T("fit"), () => { var f = new Flyout(170); f.Item(T("fit"), "Ctrl+0", () => Do("fit")).Item(T("actual"), "Ctrl+1", () => Do("actual")).Line().Item(T("zoomIn"), "Ctrl++", () => Do("bigger")).Item(T("zoomOut"), "Ctrl+-", () => Do("smaller")); f.Open(Native.Cursor(), true); }, Look.Hot)); var z = Look.Text(Math.Round(View.Width * K) + " × " + Math.Round(View.Height * K), 12, Look.Soft); z.Margin = new Thickness(9, 0, 0, 0); left.Children.Add(z);
        if (tool == Tool.crop) { right.Children.Add(Button(T("cancel"), null, () => { board.CancelCrop(); Use(Tool.pick); })); right.Children.Add(Button(T("tool.crop"), null, () => Use(Tool.pick), true)); } else { right.Children.Add(Cell(Icon_("pin", Look.Ink), 34, T("pin"), () => Do("pin"), Look.Hot)); right.Children.Add(Button(T("copy"), T("ed.copyTip"), () => Do("copy"))); right.Children.Add(Button(T("save"), T("ed.saveTip", Prefs.FolderName), () => Do("save"), true)); }
        // 直接把畫好的圖拖進聊天視窗或資料夾
        var t = Look.Text("⠿ " + T("ed.drag"), 12, Look.Soft); t.HorizontalAlignment = HorizontalAlignment.Center; var h = new Border { Width = Math.Max(104, Wide(t) + 28), Height = 28, CornerRadius = new CornerRadius(14), Background = Look.Hot, Child = t, Cursor = Cursors.Hand, ToolTip = T("ed.dragTip"), HorizontalAlignment = HorizontalAlignment.Center }; Point? down = null; h.MouseLeftButtonDown += (s, e) => { down = e.GetPosition(h); h.CaptureMouse(); }; h.MouseLeftButtonUp += delegate { down = null; h.ReleaseMouseCapture(); };
        h.MouseMove += (s, e) => { if (down == null || (e.GetPosition(h) - down.Value).Length < 4) return; down = null; h.ReleaseMouseCapture(); Commit(); if (DragOut.Go(h, Item.File, Item.Thumb)) Done(); }; foot.Children.Add(h);
    }
    static double Wide(TextBlock t) { t.Measure(new Size(999, 99)); return t.DesiredSize.Width; }
    public void Scrolled(Point p) { board.BringIntoView(new Rect(p.X - 12, p.Y - 12, 24, 24)); }
}

/// 畫布：底圖一層、標註一層，畫線時只重畫標註，長截圖才不會卡
class Board : Grid {
    readonly Editor ed; readonly Sheet photo, ink; readonly Canvas over = new Canvas(); readonly Dictionary<Guid, KeyValuePair<Mark, Mark.Patch>> made = new Dictionary<Guid, KeyValuePair<Mark, Mark.Patch>>(); Mark live, from, editing; TextBox box; Point start; bool moved; string grab; int knob; Rect was; Guid? born; public Rect? Cropping { get; private set; }
    class Sheet : FrameworkElement { public Action<DrawingContext> Paint; protected override void OnRender(DrawingContext dc) { Paint(dc); } }
    public Board(Editor e) { ed = e; Focusable = true; FocusVisualStyle = null; Background = Brushes.Transparent; HorizontalAlignment = HorizontalAlignment.Center; VerticalAlignment = VerticalAlignment.Center; photo = new Sheet { Paint = Photo }; RenderOptions.SetBitmapScalingMode(photo, BitmapScalingMode.HighQuality); ink = new Sheet { Paint = Ink }; foreach (var v in new UIElement[] { photo, ink, over }) Children.Add(v); InputMethod.SetIsInputMethodEnabled(this, false); Fit(); }
    double Z { get { return ed.Zoom; } } public bool Typing { get { return box != null; } }
    /// 畫布只露出裁切後的那一塊；座標一律是整張圖的點
    public void Fit() { var r = ed.View; Width = Math.Max(1, r.Width * Z); Height = Math.Max(1, r.Height * Z); photo.InvalidateVisual(); if (box != null) Seat(); }
    public void Redraw() { ink.InvalidateVisual(); }
    Transform At() { var r = ed.View; return new MatrixTransform(Z, 0, 0, Z, -r.X * Z, -r.Y * Z); }
    void Photo(DrawingContext dc) { dc.PushTransform(At()); dc.PushClip(new RectangleGeometry(ed.View)); Pic.Put(dc, ed.Base, ed.Full); dc.Pop(); dc.Pop(); }
    /// 馬賽克和螢光筆算過就留著，標註沒變不重算
    Mark.Patch Patch(Mark m) { KeyValuePair<Mark, Mark.Patch> p; if (made.TryGetValue(m.Id, out p) && p.Key.Same(m)) return p.Value; var n = m.Make(ed.Base, ed.K); made[m.Id] = new KeyValuePair<Mark, Mark.Patch>(m, n); return n; }
    void Ink(DrawingContext dc) {
        dc.PushTransform(At()); dc.PushClip(new RectangleGeometry(ed.View)); foreach (var m in Mark.Order(live == null ? ed.Now.Marks : ed.Now.Marks.Concat(new[] { live }))) if (editing == null || m.Id != editing.Id) m.Draw(dc, Patch); dc.Pop(); double z = 1 / Z; var c = ed.Chosen;
        if (c != null && (editing == null || c.Id != editing.Id)) { if (c.Knobs.Length == 0) { var r = c.Rect; r.Inflate(5 * z, 5 * z); dc.DrawRectangle(null, new Pen(Shape.Coral, 1.5 * z) { DashStyle = new DashStyle(new[] { 3.3, 2.7 }, 0) }, r); } foreach (var p in c.Knobs) Knob(dc, p, z); }
        if (Cropping != null) {
            var r = Cropping.Value; var g = new CombinedGeometry(GeometryCombineMode.Exclude, new RectangleGeometry(ed.Full), new RectangleGeometry(r)); dc.DrawGeometry(Shape.Grey(0, .5), null, g); var thin = new Pen(Shape.Grey(1, .35), z); for (int i = 1; i < 3; i++) { double x = r.X + r.Width * i / 3, y = r.Y + r.Height * i / 3; dc.DrawLine(thin, new Point(x, r.Top), new Point(x, r.Bottom)); dc.DrawLine(thin, new Point(r.Left, y), new Point(r.Right, y)); }
            dc.DrawRectangle(null, new Pen(Brushes.White, 1.5 * z), r); foreach (var p in Mark.Corners(r)) Knob(dc, p, z);
        } dc.Pop();
    }
    static void Knob(DrawingContext dc, Point p, double z) { dc.DrawEllipse(Shape.Grey(0, .18), null, p, 6.4 * z, 6.4 * z); dc.DrawEllipse(Brushes.White, new Pen(Shape.Coral, 1.5 * z), p, 4.5 * z, 4.5 * z); }

    // 裁切

    public void StartCrop() { Cropping = ed.Now.Crop ?? ed.Full; Fit(); }
    public void ApplyCrop() { if (Cropping == null) return; var q = Rect.Intersect(Cropping.Value, ed.Full); Cropping = null; double k = ed.K; if (!q.IsEmpty) q = new Rect(new Point(Math.Round(q.X * k) / k, Math.Round(q.Y * k) / k), new Point(Math.Round(q.Right * k) / k, Math.Round(q.Bottom * k) / k)); ed.Cut(q.IsEmpty || q == ed.Full || q.Width < 4 || q.Height < 4 ? (Rect?)null : q); }
    public void CancelCrop() { Cropping = ed.Now.Crop ?? ed.Full; }

    // 滑鼠

    Point P(MouseEventArgs e) { var p = e.GetPosition(this); var r = ed.View; return new Point(p.X / Z + r.X, p.Y / Z + r.Y); }
    int Near(Point[] l, Point p) { int best = -1; double d = 11 / Z; for (int i = 0; i < l.Length; i++) if ((l[i] - p).Length < d) { best = i; d = (l[i] - p).Length; } return best; }
    /// 拿著畫圖工具時，碰到既有標註的線就是要移動它；手畫的筆不這樣，才不會一筆畫不下去
    Mark Movable(Point p) { double s = 6 / Z; var c = ed.Chosen; if (c != null && c.Hit(p, s)) return c; var u = ed.Now.Marks.LastOrDefault(m => m.Hit(p, s)); if (ed.Tool == Tool.pick) return u; if (u == null || new[] { Tool.pen, Tool.marker, Tool.mosaic, Tool.crop }.Contains(ed.Tool) || u.Tool == Tool.mosaic || u.Tool == Tool.pen || u.Tool == Tool.marker) return null; return u; }
    protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e) {
        if (box != null) { if (box.IsMouseOver) return; EndText(); if (ed.Tool == Tool.text) { ed.Choose(null); e.Handled = true; return; } } e.Handled = true; Focus(); var p = start = P(e); moved = false; var c = ed.Chosen; CaptureMouse();
        if (Cropping != null) { was = Cropping.Value; knob = Near(Mark.Corners(was), p); grab = knob >= 0 ? "crop" : was.Contains(p) && was != ed.Full ? "cropMove" : "cropNew"; return; } if (c != null && (knob = Near(c.Knobs, p)) >= 0) { grab = "knob"; from = c; return; }
        var m = Movable(p); if (m != null) { if (e.ClickCount == 2 && m.Tool == Tool.text) { ReleaseMouseCapture(); Type(m); return; } ed.Choose(m); grab = "move"; from = m; return; } if (c != null) ed.Choose(null); var t = ed.Tool;
        if (t == Tool.pick || t == Tool.crop) { ReleaseMouseCapture(); return; } if (t == Tool.text) { ReleaseMouseCapture(); Type(new Mark(Tool.text, ed.Ink, ed.Thick, ed.Solid, new Point(p.X - 6, p.Y - 14))); return; }
        if (t == Tool.number) { var n = new Mark(Tool.number, ed.Ink, ed.Thick, false, p); n.Number = ed.Now.Marks.Where(x => x.Tool == Tool.number).Select(x => x.Number).DefaultIfEmpty(0).Max() + 1; ed.Keep(); ed.Put(n); born = n.Id; grab = "move"; from = n; return; }
        live = new Mark(t, t == Tool.marker && ed.Ink == Mark.Colors[0] ? Mark.Colors[2] : ed.Ink, ed.Thick, Mark.Fills(t) && ed.Solid, t == Tool.pen || t == Tool.marker ? new[] { p } : new[] { p, p }); grab = "draw";
    }
    static Point Straight(Tool t, Point a, Point b) { var d = b - a; if (t == Tool.line || t == Tool.arrow) { double n = d.Length, q = Math.Round(Math.Atan2(d.Y, d.X) / (Math.PI / 4)) * Math.PI / 4; return new Point(a.X + n * Math.Cos(q), a.Y + n * Math.Sin(q)); } double m = Math.Max(Math.Abs(d.X), Math.Abs(d.Y)); return new Point(a.X + (d.X < 0 ? -m : m), a.Y + (d.Y < 0 ? -m : m)); }
    protected override void OnMouseMove(MouseEventArgs e) {
        var raw = P(e); if (grab == null || !IsMouseCaptured) { Aim(raw); return; } if (!moved && (raw - start).Length < 2 / Z) return; bool first = !moved, shift = Native.Shift; moved = true; var d = raw - start; var full = ed.Full;
        if (grab == "draw") {
            if (live.Tool == Tool.pen || live.Tool == Tool.marker) { if (shift) live.Pts = new List<Point> { start, Math.Abs(d.X) > Math.Abs(d.Y) ? new Point(raw.X, start.Y) : new Point(start.X, raw.Y) }; else if ((live.Pts.Last() - raw).Length > 1.2 / Z) live.Pts.Add(raw); } else live.Pts[1] = shift ? Straight(live.Tool, start, raw) : raw; live = live.With(m => { }); Redraw();
        } else if (grab == "move") { if (first && born != from.Id) ed.Keep(); ed.Put(from.With(m => m.Shift(d))); } else if (grab == "knob") { if (first) ed.Keep(); var r = from.Rect; var q = shift && (from.Tool == Tool.line || from.Tool == Tool.arrow) ? Straight(from.Tool, from.Pts[1 - knob], raw) : raw; ed.Put(from.With(m => m.Drag(knob, q, r))); }
        else { Rect q; if (grab == "crop") q = VeilView.Stretch(was, knob, raw); else if (grab == "cropMove") q = new Rect(Math.Max(0, Math.Min(was.X + d.X, full.Width - was.Width)), Math.Max(0, Math.Min(was.Y + d.Y, full.Height - was.Height)), was.Width, was.Height); else q = new Rect(start, raw); q.Intersect(full); if (!q.IsEmpty) Cropping = q; Redraw(); }
        var o = e.GetPosition(this); if (!new Rect(0, 0, Width, Height).Contains(o) || grab != "draw" || moved) ed.Scrolled(new Point(Math.Max(0, Math.Min(o.X, Width)), Math.Max(0, Math.Min(o.Y, Height))));
    }
    protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e) { if (grab == null) return; e.Handled = true; ReleaseMouseCapture(); Finish(); Aim(P(e)); }
    protected override void OnLostMouseCapture(MouseEventArgs e) { if (grab != null) Finish(); }
    void Finish() { bool drew = grab == "draw"; grab = null; born = null; var m = live; live = null; if (drew && m != null) { var r = m.Rect; bool free = m.Tool == Tool.pen || m.Tool == Tool.marker; if (free || r.Width >= 4 || r.Height >= 4) { ed.Keep(); ed.Put(m); if (!free) ed.Choose(m); } } Redraw(); }
    void Aim(Point p) {
        var all = new[] { Cursors.SizeNWSE, Cursors.SizeNS, Cursors.SizeNESW, Cursors.SizeWE }; Cursor c; int k; var m = ed.Chosen; if (Cropping != null) c = (k = Near(Mark.Corners(Cropping.Value), p)) >= 0 ? all[k % 4] : Cropping.Value.Contains(p) && Cropping != ed.Full ? Cursors.SizeAll : Cursors.Cross;
        else if (m != null && (k = Near(m.Knobs, p)) >= 0) c = m.Knobs.Length == 8 ? all[k % 4] : Cursors.Cross; else if (Movable(p) != null) c = Cursors.SizeAll; else c = ed.Tool == Tool.pick ? Cursors.Arrow : ed.Tool == Tool.text ? Cursors.IBeam : Cursors.Cross; if (Cursor != c) Cursor = c;
    }

    // 打字

    void Type(Mark m) { editing = m; ed.Choose(null); box = new TextBox { AcceptsReturn = true, Text = m.Text, BorderThickness = new Thickness(1), BorderBrush = Shape.Fill("#B3FF7A59"), Padding = new Thickness(3, 2, 3, 2), FontWeight = FontWeights.SemiBold, FontFamily = Words.Font, MinWidth = 24 }; InputMethod.SetIsInputMethodEnabled(box, true); over.Children.Add(box); Restyle(); Redraw(); box.Focus(); box.SelectAll(); }
    public void Restyle() { if (box == null) return; editing = editing.With(m => { m.Color = ed.Ink; m.Size = ed.Thick; m.Fill = ed.Solid; }); box.FontSize = editing.Letter; box.Foreground = box.CaretBrush = editing.TextInk; box.Background = editing.Fill ? Shape.Fill(editing.Color) : Brushes.Transparent; Seat(); }
    void Seat() { var r = ed.View; box.LayoutTransform = new ScaleTransform(Z, Z); Canvas.SetLeft(box, (editing.Pts[0].X - r.X) * Z); Canvas.SetTop(box, (editing.Pts[0].Y - r.Y) * Z); }
    public void EndText() {
        if (box == null) return; var m = editing; string s = box.Text.Replace("\r\n", "\n").Trim(); over.Children.Remove(box); box = null; editing = null; bool old = ed.Now.Marks.Any(x => x.Id == m.Id); if (s == "") { if (old) { ed.Keep(); ed.Put(null, m.Id); } } else { var n = m.With(x => x.Text = s); if (!old || !ed.Now.Marks.First(x => x.Id == m.Id).Same(n)) { ed.Keep(); ed.Put(n); } } Focus(); Redraw();
    }
    public void Twin() { var c = ed.Chosen; if (c == null) return; var m = c.With(x => { x.Id = Guid.NewGuid(); x.Shift(new Vector(14, 14)); }); ed.Keep(); ed.Put(m); ed.Choose(m); }
}
