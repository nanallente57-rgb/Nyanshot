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

/// 截完之後角落的縮圖卡片（便利貼貓）：滑過去有複製、儲存、標註、釘住，也能直接拖出去
static class Shelf {
    public static readonly List<Card> Cards = new List<Card>(); public static readonly List<Item> Closed = new List<Item>(); public static bool Right { get { return Prefs.On("right"); } }
    public static Card Add(Item t) {
        var c = new Card(t); Cards.Add(c); Arrange(c); c.Hello(); int n = Prefs.Int("auto"); if (n <= 0) return c;   // 放久了自己收起來；滑鼠還在上面就再等等
        var w = new DispatcherTimer { Interval = TimeSpan.FromSeconds(n) }; w.Tick += delegate { w.Interval = TimeSpan.FromSeconds(1); if (!Cards.Contains(c)) w.Stop(); else if (!c.Hovering && c.Busy == null) { w.Stop(); Shut(c); } }; w.Start(); return c;
    }
    public static void Arrange(Card fresh) {
        var all = Mon.All; foreach (var m in all) {
            double k = m.K, y = m.Work.Bottom - 16 * k;
            foreach (var c in Enumerable.Reverse(Cards).Where(x => x.Item.Home.Id == m.Id || m == all[0] && !all.Any(a => a.Id == x.Item.Home.Id)).ToList()) {
                if (c == fresh) c.First(m); var z = Native.Box(c).Size; var to = new Point(Right ? m.Work.Right - 16 * k - z.Width + Card.Air * k : m.Work.X + 16 * k - Card.Air * k, y - z.Height + Card.Air * k); y -= z.Height - Card.Air * 2 * k + 4 * k; if (y < m.Work.Y && c != Cards.Last()) { Shut(c); continue; }   // 疊滿了，最舊的收起來
                if (c == fresh) { Native.Move(c, to.X + (Right ? 60 : -60) * k, to.Y); c.Fade(1); } c.Slide(to);
            }
        }
    }
    public static void Shut(Card c, bool keep = true) { if (!Cards.Remove(c)) return; if (keep) { c.Item.Rest(); Closed.Add(c.Item); if (Closed.Count > 12) Closed.RemoveAt(0); } c.Leave(); Arrange(null); }
    public static void ShutAll() { foreach (var c in Cards.ToList()) Shut(c); }
    public static void Reopen() { if (Closed.Count == 0) return; var t = Closed[Closed.Count - 1]; Closed.RemoveAt(Closed.Count - 1); if (!t.Here) { Reopen(); return; } t.Wake(); t.Home = Mon.Mouse; Add(t); }
}

class Card : Ghost {
    public const double Wide = 220, Low = 40, Air = 14;   // Air：四周留給影子的地方
    public readonly Item Item; readonly Canvas all = new Canvas(), hood = new Canvas(); readonly Border pic; readonly Face face; readonly TextBlock note; readonly double tall, box; readonly DateTime born = DateTime.UtcNow; Knob pen; Point? down; public bool Hovering { get; private set; } string busy; readonly DispatcherTimer slide = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(15) }; Point from, to; DateTime since; bool gone;
    public Card(Item t) {
        Item = t; var m = t.Home; double r = t.Thumb == null ? .6 : t.Thumb.PixelHeight / (double)t.Thumb.PixelWidth, most = Math.Floor(Math.Min(460, (m.Work.Height / m.K - 24) / 2 - Shape.Edge - Shape.Strip - Shape.Ear)), w = Wide - Shape.Edge * 2; box = Math.Round(Math.Min(Math.Max(w * r, Low), most)); tall = box + Shape.Edge + Shape.Strip + Shape.Ear;
        all.Width = Wide + Air * 2; all.Height = tall + Air * 2; Content = all; var cat = t.Cat; var paper = new System.Windows.Shapes.Path { Data = Shape.Outline(Wide, tall), Fill = cat.Paper, Effect = new DropShadowEffect { BlurRadius = 11, ShadowDepth = 2.5, Direction = 270, Opacity = .34 } }; Put(paper, 0, 0);
        double soft = Shape.Round - Shape.Edge; bool flat = r * w < box - 1; double whole = t.Image != null ? t.Image.PixelHeight / (double)t.Image.PixelWidth : r; pic = new Border { Width = w, Height = box, CornerRadius = new CornerRadius(soft), BorderBrush = Shape.Grey(0, .1), BorderThickness = new Thickness(.6), Background = flat ? null : Shape.Grey(.93, 1) };
        if (t.Thumb != null) { var b = new ImageBrush(t.Thumb) { Stretch = flat ? Stretch.Uniform : Stretch.UniformToFill, AlignmentY = flat ? AlignmentY.Center : AlignmentY.Top }; RenderOptions.SetBitmapScalingMode(b, BitmapScalingMode.HighQuality); var g = new Grid(); g.Children.Add(new Border { CornerRadius = new CornerRadius(soft), Background = b }); if (whole * w > box + 1) g.Children.Add(new Border { Height = 26, VerticalAlignment = VerticalAlignment.Bottom, CornerRadius = new CornerRadius(0, 0, soft, soft), Background = new LinearGradientBrush(Color.FromArgb(0, 255, 255, 255), Color.FromArgb(242, 255, 255, 255), 90) }); pic.Child = g; }   // 比卡片還長：只露出上面，底下淡掉
        Put(pic, Shape.Edge, Shape.Ear + Shape.Strip); Put(hood, Shape.Edge, Shape.Ear + Shape.Strip); hood.Width = w; hood.Height = box; hood.Opacity = 0; hood.IsHitTestVisible = false; Put(face = new Face(cat), 0, Shape.Ear); Buttons();
        note = Look.Text("", 10.5, cat.Words); Put(note, 0, 0); Fresh();
        MouseEnter += delegate { if (busy != null) return; Hood(true); }; MouseLeave += delegate { Hood(false); if (pen != null) pen.Lit = false; }; MouseMove += Moved; MouseLeftButtonDown += Pressed; MouseLeftButtonUp += Released; MouseRightButtonUp += delegate { Menu(); }; slide.Tick += delegate { Step(); }; Closed += delegate { slide.Stop(); };
        KeyDown += (s, e) => { if (e.Key == Key.Escape) Do("shut"); };
    }
    void Put(UIElement e, double x, double y) { Canvas.SetLeft(e, x + Air); Canvas.SetTop(e, y + Air); all.Children.Add(e); }
    /// 貓臉，會眨眼。at 是紙的上緣最左邊
    public class Face : FrameworkElement { Cat cat; bool wink; public Face(Cat c) { cat = c; IsHitTestVisible = false; } public void Wink(bool y) { if (y != wink) { wink = y; InvalidateVisual(); } } public Cat Cat { set { cat = value; InvalidateVisual(); } } protected override void OnRender(DrawingContext dc) { cat.Face(dc, new Point(0, 0), Shape.K, wink); } }

    public void Speak() { Buttons(); }
    void Buttons() {
        hood.Children.Clear(); hood.Children.Add(new Border { Width = hood.Width, Height = hood.Height, CornerRadius = new CornerRadius(Shape.Round - Shape.Edge), Background = Shape.Grey(0, .5) }); double w = hood.Width, h = box, m = w / 2; bool video = Item.Kind == Kind.video, image = Item.Kind == Kind.image;
        Action<string, string, string, double, double, double, double, string> put = (t, icon, tip, x, y, a, b, act) => { var k = new Knob(t, icon, tip, a, b, () => Do(act)) { Tint = Item.Cat.Collar }; Canvas.SetLeft(k, x); Canvas.SetTop(k, y); hood.Children.Add(k); if (act == "edit") pen = k; };
        double text = Math.Max(68, Math.Max(Knob.Room(T("copy")), Knob.Room(T("save"))) + 22);
        if (h < 92) {   // 扁的：排成一排
            double t = Math.Max(46, text - 22); var row = new List<object[]> { new object[] { null, "close", T("card.close"), 22.0, "shut" }, new object[] { T("copy"), null, null, t, "copy" }, new object[] { T("save"), null, null, t, "save" } }; if (image) { row.Add(new object[] { null, "edit", T("annotate"), 22.0, "edit" }); row.Add(new object[] { null, "pin", T("pin"), 22.0, "pin" }); } if (video) { row.Add(new object[] { null, "cut", T("trim"), 22.0, "edit" }); row.Add(new object[] { "GIF", null, null, 36.0, "gif" }); }
            double x = Math.Round(m - (row.Sum(r => (double)r[3]) + 5 * (row.Count - 1)) / 2); foreach (var r in row) { put((string)r[0], (string)r[1], (string)r[2], x, Math.Round(h / 2 - 11), (double)r[3], 22, (string)r[4]); x += (double)r[3] + 5; } return;
        }
        put(T("copy"), null, null, m - text / 2, h / 2 - 29, text, 26, "copy"); put(T("save"), null, null, m - text / 2, h / 2 + 3, text, 26, "save"); put(null, "close", T("card.close"), 9, 9, 24, 24, "shut");
        if (image) { put(null, "pin", T("pin"), w - 33, 9, 24, 24, "pin"); put(null, "edit", T("annotate"), 9, h - 33, 24, 24, "edit"); } if (video) { put(null, "cut", T("trim"), 9, h - 33, 24, 24, "edit"); put("GIF", null, null, w - 47, h - 33, 38, 24, "gif"); }
    }
    void Fresh() { int s = (int)Math.Round(Item.Seconds); Say(Item.Kind == Kind.video ? "▶ " + s / 60 + ":" + (s % 60).ToString("00") : Item.Kind == Kind.gif ? "GIF" : Item.Image == null ? "" : Item.Image.PixelWidth + " × " + Item.Image.PixelHeight); }
    /// 寫在貓右邊
    void Say(string s) { note.Text = s; note.Measure(new Size(999, 99)); Canvas.SetLeft(note, Air + Wide - note.DesiredSize.Width - 11); Canvas.SetTop(note, Air + Shape.Ear + (Shape.Strip + 1) / 2 - note.DesiredSize.Height / 2); }
    /// 正在忙的時候寫在貓旁邊的那一句
    public string Busy { get { return busy; } set { busy = value; if (value != null) { Say(value); Hood(false); } else Fresh(); pic.Opacity = value == null ? 1 : .45; } }
    /// 剛出現時眨一下
    public void Hello() { App.Later(.45, () => { face.Wink(true); App.Later(.28, () => { if (!Hovering) face.Wink(false); }); }); }
    void Hood(bool on) { Hovering = on; hood.IsHitTestVisible = on; hood.BeginAnimation(OpacityProperty, new DoubleAnimation(on ? 1 : 0, TimeSpan.FromSeconds(.12))); face.Wink(on); }

    // 位置和進場、離場

    public void First(Mon m) { Opacity = 0; Native.Move(this, m.Work.X + 8, m.Work.Y + 8); Show(); UpdateLayout(); Native.Raise(this); }
    public void Fade(double a) { BeginAnimation(OpacityProperty, new DoubleAnimation(a, TimeSpan.FromSeconds(Look.Still ? 0 : .2))); }
    public void Slide(Point p) { if (slide.IsEnabled && to == p) return; from = Native.Box(this).TopLeft; to = p; since = DateTime.UtcNow; if (Look.Still || from == to) { Native.Move(this, p.X, p.Y); return; } slide.Start(); }
    void Step() { double t = Math.Min(1, (DateTime.UtcNow - since).TotalSeconds / .28), e = 1 - Math.Pow(1 - t, 3); var p = from + (to - from) * e; Native.Move(this, p.X, p.Y); if (t >= 1) { slide.Stop(); if (gone) Close(); } }
    public void Leave() { gone = true; IsHitTestVisible = false; if (Look.Still) { Close(); return; } Fade(0); var p = Native.Box(this).TopLeft; Slide(new Point(p.X + (Shelf.Right ? 50 : -50) * K, p.Y)); }

    public void Do(string a) {
        if (!Shelf.Cards.Contains(this)) return;   // 正在收起來的不再理，免得點兩下開出兩個
        if (a == "copy") { if (Item.Copy()) Shelf.Shut(this); } else if (a == "save") { if (Native.Alt ? Item.SaveAs() : Item.Save() != null) Shelf.Shut(this); } else if (a == "saveAs") Item.SaveAs(); else if (a == "shut") Shelf.Shut(this); else if (a == "all") Shelf.ShutAll();
        else if (a == "pin") { Item.Wake(); if (Item.Image != null) Pin.Show_(Item.Image, Item.K, Item.Home, Item.Cat); Shelf.Shut(this); }
        else if (a == "edit") { if (Item.Kind == Kind.image) { Shelf.Shut(this, false); Item.Wake(); Editor.Open(Item); } else if (Item.Kind == Kind.video) { Shelf.Shut(this, false); Trimmer.Open(Item); } }
        else if (a == "gif" && busy == null) { Busy = T("rec.toGif"); Movie.Gif(Item, g => { Busy = null; Shelf.Add(g); }, e => { Busy = null; App.Sorry(T("err.gif"), e.Message); }); }
    }
    /// 圖上沒有按鈕的地方；按鈕旁邊留 4 點，按偏了不算
    bool Blank(Point p) { double x = p.X - Air - Shape.Edge, y = p.Y - Air - Shape.Ear - Shape.Strip; return pen != null && busy == null && x >= 0 && y >= 0 && x <= hood.Width && y <= box && !hood.Children.OfType<Knob>().Any(k => x > Canvas.GetLeft(k) - 4 && x < Canvas.GetLeft(k) + k.Width + 4 && y > Canvas.GetTop(k) - 4 && y < Canvas.GetTop(k) + k.Height + 4); }
    void Pressed(object o, MouseButtonEventArgs e) { down = e.GetPosition(all); all.CaptureMouse(); if (e.ClickCount == 2 && Item.Kind == Kind.gif) { down = null; Do("copy"); } }
    /// 點圖的空白處就編輯（影片是剪頭尾）。卡片剛滑出來時不算，可能是本來就要點那個角落
    void Released(object o, MouseButtonEventArgs e) { all.ReleaseMouseCapture(); bool go = down != null && Blank(e.GetPosition(all)) && (DateTime.UtcNow - born).TotalSeconds > .4; down = null; if (go) Do("edit"); }
    void Moved(object o, MouseEventArgs e) {
        var p = e.GetPosition(all); if (pen != null) pen.Lit = Blank(p); if (down == null || e.LeftButton != MouseButtonState.Pressed || (p - down.Value).Length <= 4 || busy != null) return; down = null; all.ReleaseMouseCapture(); Hood(false); Fade(.35);
        bool sent = DragOut.Go(this, Item.File, Item.Thumb); if (sent && Prefs.On("dragShut") && !Native.Alt) Shelf.Shut(this); else Fade(1);
    }
    void Menu() {
        if (busy != null) return; var f = new Flyout(190); Action<string, string> add = (s, a) => f.Item(s, "", () => Do(a)); add(T("copy"), "copy"); add(T("save"), "save"); add(T("saveAs"), "saveAs"); if (Item.Kind == Kind.image) { f.Line(); add(T("annotate"), "edit"); add(T("pin"), "pin"); } if (Item.Kind == Kind.video) { f.Line(); add(T("trim"), "edit"); add(T("card.toGif"), "gif"); }
        f.Line(); add(T("card.close"), "shut"); if (Shelf.Cards.Count > 1) add(T("card.closeAll"), "all"); f.Open(Native.Cursor());
    }
}

/// 卡片和釘圖上的小按鈕：有字的是白底，只有圖示的是深色圓底
class Knob : FrameworkElement {
    readonly string text, icon; readonly Action act; bool over, lit, down; Brush tint = Shape.Coral; static readonly Brush strong = Shape.Grey(1, .95), dark = Shape.Grey(.08, .62), words = Shape.Grey(.12, 1);
    public Knob(string t, string i, string tip, double w, double h, Action a) { text = t; icon = i; act = a; Width = w; Height = h; if (tip != null) ToolTip = tip; AutomationProperties.SetName(this, t ?? tip); Cursor = Cursors.Arrow; }
    /// 亮起來的顏色：有貓的地方跟著項圈
    public Brush Tint { set { tint = value; InvalidateVisual(); } }
    /// 點旁邊的圖也會做同一件事的時候，跟著亮
    public bool Lit { set { if (lit != value) { lit = value; InvalidateVisual(); } } }
    static FormattedText Words(string s, Brush b) { return new FormattedText(s, System.Globalization.CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, new Typeface(global::Words.Font, FontStyles.Normal, FontWeights.SemiBold, FontStretches.Normal), 12, b, 1); }
    public static double Room(string s) { return Words(s, words).Width; }
    protected override void OnRender(DrawingContext dc) {
        bool on = over || lit; dc.DrawRoundedRectangle(on ? tint : text != null ? strong : dark, null, new Rect(0, 0, Width, Height), Height / 2, Height / 2);
        if (text != null) { var t = Words(text, on ? Brushes.White : words); dc.DrawText(t, new Point((Width - t.Width) / 2, (Height - t.Height) / 2)); } else { double s = Height * .72; dc.PushTransform(new TranslateTransform((Width - s) / 2, (Height - s) / 2)); Icons.Draw(dc, icon, Brushes.White, s, 2.3); dc.Pop(); }
    }
    protected override void OnMouseEnter(MouseEventArgs e) { over = true; InvalidateVisual(); } protected override void OnMouseLeave(MouseEventArgs e) { over = down = false; InvalidateVisual(); }
    protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e) { down = true; e.Handled = true; Opacity = .7; } protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e) { Opacity = 1; if (down) { e.Handled = true; down = false; act(); } }
    protected override System.Windows.Automation.Peers.AutomationPeer OnCreateAutomationPeer() { return new Peer(this); }
    class Peer : System.Windows.Automation.Peers.FrameworkElementAutomationPeer, System.Windows.Automation.Provider.IInvokeProvider {
        public Peer(Knob k) : base(k) { } protected override System.Windows.Automation.Peers.AutomationControlType GetAutomationControlTypeCore() { return System.Windows.Automation.Peers.AutomationControlType.Button; }
        public override object GetPattern(System.Windows.Automation.Peers.PatternInterface p) { return p == System.Windows.Automation.Peers.PatternInterface.Invoke ? this : base.GetPattern(p); } public void Invoke() { Owner.Dispatcher.BeginInvoke(((Knob)Owner).act); }
    }
}

/// 把檔案拖出去；手邊跟著一張小圖
static class DragOut {
    public static bool Go(DependencyObject from, string file, BitmapSource thumb) {
        Follow f = null; QueryContinueDragEventHandler tick = null; var e = (UIElement)from;
        try {
            var d = new DataObject(); var l = new System.Collections.Specialized.StringCollection(); l.Add(file); d.SetFileDropList(l); if (thumb != null) { f = new Follow(thumb); f.Appear(Mon.Mouse, z => f.Beside()); tick = delegate { var p = f.Beside(); Native.Move(f, p.X, p.Y); }; e.QueryContinueDrag += tick; }
            return DragDrop.DoDragDrop(from, d, DragDropEffects.Copy) != DragDropEffects.None;
        } catch (System.Runtime.InteropServices.COMException) { return false; } finally { if (tick != null) e.QueryContinueDrag -= tick; if (f != null) f.Close(); }
    }
    class Follow : Ghost { public Follow(BitmapSource i) { Through = true; double k = Math.Min(130.0 / i.PixelWidth, 150.0 / i.PixelHeight); Content = new Border { CornerRadius = new CornerRadius(6), Opacity = .82, Width = i.PixelWidth * k, Height = i.PixelHeight * k, Background = new ImageBrush(i), BorderBrush = Shape.Grey(0, .2), BorderThickness = new Thickness(.6) }; } public Point Beside() { var p = Native.Cursor(); return new Point(p.X + 14, p.Y + 16); } }
}
