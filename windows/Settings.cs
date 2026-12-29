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
using Forms = System.Windows.Forms;

/// 設定：上面一排分頁，下面標籤靠右、選項靠左
class Settings : Window {
    static Settings now; static readonly string[] tabs = { "general", "keys", "shelf", "record", "shots", "about" }; string tab = "general"; readonly StackPanel top = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 8, 0, 9) }; readonly StackPanel page = new StackPanel { Margin = new Thickness(0, 20, 0, 24) }; Action untake; Brush faint;
    public static void Open(string t = null) { if (now == null) { now = new Settings(); if (t != null) now.tab = t; now.Fill(); now.Show(); } else if (t != null) { now.tab = t; now.Fill(); } if (now.WindowState == WindowState.Minimized) now.WindowState = WindowState.Normal; now.Activate(); Native.SetForegroundWindow(Native.Handle(now)); }
    public static void Shut() { if (now != null) now.Close(); }
    Settings() {
        Look.Refresh(); Width = 640; SizeToContent = SizeToContent.Height; ResizeMode = ResizeMode.CanMinimize; WindowStartupLocation = WindowStartupLocation.CenterScreen; FontSize = 13; UseLayoutRounding = true; Icon = Badge.Image(64); var v = new StackPanel(); v.Children.Add(top); v.Children.Add(new Border { Height = 1, Background = Look.Rule }); v.Children.Add(page); Content = v; Background = Look.Back; Foreground = Look.Ink; faint = Shape.Grey(Look.Dark ? 1 : 0, .035);
        SourceInitialized += delegate { Native.DarkTitle(this, Look.Dark); }; Closed += delegate { if (untake != null) untake(); now = null; }; Deactivated += delegate { if (untake != null) untake(); }; PreviewKeyDown += (s, e) => { if (untake == null && e.Key == Key.Escape) Close(); };
    }
    void Fill() {
        if (untake != null) untake(); Title = T("set.title"); FontFamily = Words.Font; top.Children.Clear(); page.Children.Clear();
        foreach (string t in tabs) { string x = t; bool on = t == tab; var ink = on ? Shape.Coral : Look.Soft; var c = new StackPanel { MinWidth = 62, Margin = new Thickness(9, 8, 9, 7) }; string icon = t == "general" ? "gear" : t == "shelf" ? "clicks" : t == "record" ? "record" : t == "shots" ? "camera" : t; c.Children.Add(t == "about" ? Head(ink) : new Glyph(icon, 24, ink, 1.6) { HorizontalAlignment = HorizontalAlignment.Center }); var n = Look.Text(T("tab." + t), 12, ink); n.HorizontalAlignment = HorizontalAlignment.Center; n.Margin = new Thickness(0, 4, 0, 0); c.Children.Add(n); var b = new Pick(c, T("tab." + t), () => { tab = x; Fill(); }, 10, on ? Look.Hot : null) { ToolTip = null, Margin = new Thickness(2, 0, 2, 0) }; top.Children.Add(b); }
        if (tab == "general") General(); else if (tab == "keys") Shortcuts(); else if (tab == "shelf") Thumbs(); else if (tab == "record") Video(); else if (tab == "shots") Shots(); else About();
    }
    /// 關於那一頁的小貓頭
    static UIElement Head(Brush b) { return new System.Windows.Shapes.Path { Data = Shape.Sticker, Fill = b, Stretch = Stretch.Uniform, Width = 22, Height = 24, HorizontalAlignment = HorizontalAlignment.Center }; }

    // 版面小零件

    /// 一列：左邊標籤靠右，右邊選項靠左
    void Line(string name, params UIElement[] what) { var g = new Grid { Margin = new Thickness(0, 6, 20, 6) }; g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(218) }); g.ColumnDefinitions.Add(new ColumnDefinition()); var t = Look.Text(name == "" ? "" : name + T("colon"), 13, Look.Ink); t.HorizontalAlignment = HorizontalAlignment.Right; t.VerticalAlignment = VerticalAlignment.Top; t.Margin = new Thickness(0, what.Length > 0 && what[0] is Pick ? 5 : 0, 0, 0); g.Children.Add(t); var v = new StackPanel { Margin = new Thickness(14, 0, 0, 0) }; foreach (FrameworkElement e in what) { if (v.Children.Count > 0) e.Margin = new Thickness(0, 7, 0, 0); v.Children.Add(e); } Grid.SetColumn(v, 1); g.Children.Add(v); page.Children.Add(g); }
    void Gap() { page.Children.Add(new Border { Height = 1, Background = Look.Rule, Margin = new Thickness(0, 11, 0, 11) }); }
    static TextBlock Hint(string s) { var t = Look.Text(s, 11.5, Look.Soft); t.TextWrapping = TextWrapping.Wrap; t.HorizontalAlignment = HorizontalAlignment.Left; return t; }
    /// 打勾的方塊
    static Tick Check(string s, string key, Action then = null) { return new Tick(s, Prefs.On(key), v => { Prefs.Set(key, v); if (then != null) then(); }); }
    /// 下拉選單：按下去是和貓一樣的選單
    static Pick Choice(string name, IEnumerable<KeyValuePair<string, string>> l, string now, Action<string> f) {
        var all = l.ToList(); int at = Math.Max(0, all.FindIndex(p => p.Key == now)); var t = Look.Text(all[at].Value, 13, Look.Ink); double w = all.Max(p => { var x = Look.Text(p.Value, 13, Look.Ink); x.FontFamily = Words.Font; x.Measure(new Size(999, 99)); return x.DesiredSize.Width; });
        var d = new DockPanel { LastChildFill = true, Margin = new Thickness(10, 0, 6, 0) }; var g = new Glyph("down", 16, Look.Soft, 2) { VerticalAlignment = VerticalAlignment.Center }; DockPanel.SetDock(g, Dock.Right); d.Children.Add(g); d.Children.Add(t); Pick b = null;
        b = new Pick(Framed(d, Math.Max(120, Math.Ceiling(w) + 44)), null, () => { var m = new Flyout(b.ActualWidth); for (int i = 0; i < all.Count; i++) { int n = i; m.Item(all[n].Value, "", () => { at = n; t.Text = all[n].Value; AutomationProperties.SetName(b, name + " " + t.Text); f(all[n].Key); }, true, n == at); } m.Open(b.PointToScreen(new Point(0, b.ActualHeight + 3))); }, 6, Look.Card, Look.Hot) { HorizontalAlignment = HorizontalAlignment.Left }; AutomationProperties.SetName(b, name + " " + t.Text); return b;
    }
    static Pick Choice(string name, string key, params string[] l) { return Choice(name, Enumerable.Range(0, l.Length / 2).Select(i => new KeyValuePair<string, string>(l[i * 2], l[i * 2 + 1])), Prefs.Text(key), v => { Prefs.Set(key, v); if (key == "right") Shelf.Arrange(null); }); }
    static Border Framed(UIElement e, double w) { return new Border { Child = e, MinWidth = w, Height = 28, CornerRadius = new CornerRadius(6), BorderThickness = new Thickness(1), BorderBrush = Look.Rule }; }
    static Pick Press(string s, Action a) { var t = Look.Text(s, 13, Look.Ink); t.Margin = new Thickness(14, 0, 14, 1); return new Pick(Framed(t, 88), s, a, 6, Look.Card, Look.Hot) { HorizontalAlignment = HorizontalAlignment.Left, ToolTip = null }; }

    // 各分頁

    const string run = @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run"; static string Me { get { return "\"" + System.Reflection.Assembly.GetEntryAssembly().Location + "\""; } }
    static bool Login { get { return Microsoft.Win32.Registry.GetValue(run, "Nyanshot", null) as string == Me; } set { try { using (var k = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(run.Substring(18))) if (value) k.SetValue("Nyanshot", Me); else k.DeleteValue("Nyanshot", false); } catch (UnauthorizedAccessException) { } catch (System.Security.SecurityException) { } } }
    void General() {
        Line(T("set.start"), new Tick(T("set.login"), Login, v => Login = v)); Line(T("set.sound"), Check(T("set.shutter"), "sound")); Line(T("set.menuBar"), Check(T("set.colorCat"), "color", App.Face));
        var l = new List<KeyValuePair<string, string>> { new KeyValuePair<string, string>("", "System") }; foreach (int i in new[] { 2, 0, 1, 3 }) l.Add(new KeyValuePair<string, string>(Codes[i], Names[i])); var c = Choice("Language", l, Prefs.Text("lang"), v => Dispatcher.BeginInvoke(new Action(() => { Prefs.Set("lang", v); App.Speak(); Fill(); }))); Line("Language", c); Gap();
        string other = T("set.other"), here = Prefs.FolderName; var o = new List<KeyValuePair<string, string>> { new KeyValuePair<string, string>("desktop", T("desktop")) }; bool mine = Prefs.Text("folder") != "" && here != T("desktop"); if (mine) o.Add(new KeyValuePair<string, string>("here", here)); o.Add(new KeyValuePair<string, string>("other", other));
        c = Choice(T("set.folder"), o, mine ? "here" : "desktop", v => Dispatcher.BeginInvoke(new Action(() => { if (v == "desktop") Prefs.Set("folder", ""); else if (v == "other") using (var d = new Forms.FolderBrowserDialog { SelectedPath = Prefs.Folder, Description = T("set.folder") }) if (d.ShowDialog() == Forms.DialogResult.OK) Prefs.Set("folder", d.SelectedPath); Fill(); }))); c.ToolTip = Prefs.Folder; Line(T("set.folder"), c); Gap();
        Line(T("set.after"), Hint(T("set.afterSay"))); After();
    }
    /// 截圖、錄影各自勾選的小表格
    void After() {
        var v = new StackPanel(); int n = 0; Action<UIElement, UIElement, string, double, Brush> row = (a, b, s, size, ink) => { var g = new Grid { Height = size > 12 ? 28 : 30, Background = n++ % 2 == 0 && size > 12 ? faint : Brushes.Transparent }; foreach (int w in new[] { 82, 82, 0 }) g.ColumnDefinitions.Add(new ColumnDefinition { Width = w > 0 ? new GridLength(w) : new GridLength(1, GridUnitType.Star) }); var t = Look.Text(s, size, ink); t.Margin = new Thickness(12, 0, 0, 0); int i = 0; foreach (var e in new[] { a, b, t }) { if (i < 2) ((FrameworkElement)e).HorizontalAlignment = HorizontalAlignment.Center; Grid.SetColumn(e, i++); g.Children.Add(e); } v.Children.Add(g); };
        n = 1; row(Look.Text(T("after.shot"), 12, Look.Soft), Look.Text(T("after.record"), 12, Look.Soft), T("after.what"), 12, Look.Soft); v.Children.Add(new Border { Height = 1, Background = Look.Rule }); Func<string, string, UIElement> tick = (k, s) => { if (k == null) return Look.Text("–", 13, Look.Soft); var c = Check(null, k); c.VerticalAlignment = VerticalAlignment.Center; AutomationProperties.SetName(c, s); return c; };
        foreach (var r in new[] { new[] { "card", "card", "card.rec" }, new[] { "copy", "copy", "copy.rec" }, new[] { "save", "save", "save.rec" }, new[] { "edit", "edit", null }, new[] { "pin", "pin", null }, new[] { "trim", null, "trim" } }) row(tick(r[1], T("after.shot") + " " + T("after." + r[0])), tick(r[2], T("after.record") + " " + T("after." + r[0])), T("after." + r[0]), 13, Look.Ink);
        page.Children.Add(Boxed(v, new Thickness(126, 4, 126, 0)));
    }
    static Border Boxed(UIElement e, Thickness m) { return new Border { Child = e, Margin = m, CornerRadius = new CornerRadius(8), BorderBrush = Look.Rule, BorderThickness = new Thickness(1) }; }
    void Shortcuts() {
        var v = new StackPanel(); foreach (var p in new[] { new object[] { "general", "gear", Act.all, Act.reopen, Act.clip }, new object[] { "shots", "camera", Act.area, Act.last, Act.screen, Act.window, Act.scroll, Act.timer }, new object[] { "record", "record", Act.record } }) {
            if (v.Children.Count > 0) v.Children.Add(new Border { Height = 1, Background = Look.Rule }); var h = new StackPanel { Orientation = Orientation.Horizontal, Height = 38, Margin = new Thickness(14, 0, 0, 0) }; h.Children.Add(new Glyph((string)p[1], 19, Look.Ink, 1.8) { VerticalAlignment = VerticalAlignment.Center }); var t = Look.Text(T("tab." + p[0]), 13.5, Look.Ink, true); t.Margin = new Thickness(8, 0, 0, 0); h.Children.Add(t); v.Children.Add(h);
            for (int i = 2; i < p.Length; i++) v.Children.Add(KeyRow((Act)p[i], i % 2 == 0));
        }
        page.Children.Add(Boxed(v, new Thickness(28, 0, 28, 0))); var b = Press(T("key.reset"), () => { foreach (Act a in Enum.GetValues(typeof(Act))) Prefs.Forget("key." + a); App.Keys.Reload(); Fill(); }); b.HorizontalAlignment = HorizontalAlignment.Right; b.Margin = new Thickness(0, 14, 28, 0); page.Children.Add(b);
    }
    UIElement KeyRow(Act a, bool shade) {
        var d = new DockPanel { Height = 35, Background = shade ? faint : Brushes.Transparent, LastChildFill = true }; string s = Keys.Label(a); bool has = s != ""; var clear = new Pick(new Border { Width = 24, Height = 24, Child = new Glyph(has ? "close" : null, 12, Look.Soft, 2) { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center } }, has ? T("key.clear") : null, () => { App.Keys.Set(a, ModifierKeys.None, Key.None); Fill(); }, 6) { IsEnabled = has, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(4, 0, 10, 0) }; DockPanel.SetDock(clear, Dock.Right); d.Children.Add(clear);
        var t = Look.Text(has ? s : T("key.set"), 12.5, has ? Look.Ink : Look.Soft); t.HorizontalAlignment = HorizontalAlignment.Center; var box = new Border { Width = 168, Height = 26, Child = t, CornerRadius = new CornerRadius(6), BorderThickness = new Thickness(1), BorderBrush = has ? Look.Rule : Brushes.Transparent }; Pick b = null; b = new Pick(box, App.Name(a) + " " + t.Text, () => Record(a, box, t), 6, has ? Look.Card : Look.Hot) { ToolTip = null, VerticalAlignment = VerticalAlignment.Center }; DockPanel.SetDock(b, Dock.Right); d.Children.Add(b);
        if (App.Keys.Taken(a)) { var w = Look.Text(T("key.taken"), 11.5, Shape.Coral); w.Margin = new Thickness(0, 0, 10, 0); DockPanel.SetDock(w, Dock.Right); d.Children.Add(w); } var n = Look.Text(App.Name(a), 13, Look.Ink); n.Margin = new Thickness(41, 0, 0, 0); d.Children.Add(n); return d;
    }
    /// 按下新的組合：先把現有的快速鍵放開，才不會按到就開始截圖
    void Record(Act a, Border box, TextBlock t) {
        if (untake != null) { untake(); return; } App.Keys.Off(); t.Text = T("key.press"); t.Foreground = box.BorderBrush = Shape.Coral; KeyEventHandler down = null, up = null; Action<Key, ModifierKeys> put = (k, m) => { untake(); App.Keys.Set(a, m, k); Fill(); };
        down = (s, e) => { ModifierKeys m; Key k; e.Handled = true; if (e.Key == Key.Escape && Keyboard.Modifiers == ModifierKeys.None) { untake(); Fill(); } else if (Keys.Good(e, out m, out k)) put(k, m); }; up = (s, e) => { if ((e.Key == Key.System ? e.SystemKey : e.Key) == Key.Snapshot) { e.Handled = true; put(Key.Snapshot, Keyboard.Modifiers); } };   // PrtSc 只有放開時才收得到
        MouseButtonEventHandler away = (s, e) => { if (untake != null) { untake(); Dispatcher.BeginInvoke(new Action(Fill)); } }; PreviewKeyDown += down; PreviewKeyUp += up; PreviewMouseDown += away; untake = () => { untake = null; PreviewKeyDown -= down; PreviewKeyUp -= up; PreviewMouseDown -= away; App.Keys.Reload(); }; Keyboard.Focus(this); Focus();
    }
    void Thumbs() {
        var c = Choice(T("th.place"), "right", "0", T("th.left"), "1", T("th.right")); Line(T("th.place"), c); Line(T("th.cats"), Check(T("th.turn"), "cats")); Line(T("th.pinned"), Check(T("th.note"), "pinCat"), Hint(T("th.noteSay"))); Gap();
        c = Choice(T("th.auto"), "auto", "0", T("th.never"), "10", T("th.after10"), "30", T("th.after30"), "60", T("th.after60")); Line(T("th.auto"), c, Hint(T("th.autoSay"))); Line(T("th.dragged"), Check(T("th.shut"), "dragShut"), Hint(T("th.draggedSay"))); Line(T("th.saveButton"), Hint(T("th.saveSay", Prefs.FolderName)));
    }
    void Video() {
        var ring = Check(T("vid.ring"), "clicks"); ring.IsEnabled = Prefs.On("recCursor"); Line(T("vid.pointer"), Check(T("vid.showPointer"), "recCursor", () => ring.IsEnabled = Prefs.On("recCursor")), ring); Line(T("set.sound"), Check(T("vid.mic"), "mic"), Check(T("vid.audio"), "audio")); Gap();
        var c = Choice(T("vid.video"), "fps", "30", T("vid.fps", 30), "60", T("vid.fps", 60)); Line(T("vid.video"), c, Check(T("vid.half"), "half")); c = Choice("GIF", "gifWidth", "640", T("vid.width", 640), "960", T("vid.width", 960), "1280", T("vid.width", 1280)); Line("GIF", c, Hint(T("vid.widthSay")));
    }
    void Shots() {
        var c = Choice(T("shot.format"), "jpeg", "0", "PNG", "1", "JPEG"); Line(T("shot.format"), c); Line(T("shot.window"), Check(T("shot.shadow"), "shadow")); Gap(); c = Choice(T("shot.timer"), "wait", "3", T("shot.seconds", 3), "5", T("shot.seconds", 5), "10", T("shot.seconds", 10)); Line(T("shot.timer"), c); Line(T("vid.pointer"), Check(T("shot.pointer"), "cursor"));
    }
    void About() {
        var i = new Image { Source = Badge.Image(256), Width = 104, Height = 104, HorizontalAlignment = HorizontalAlignment.Center }; RenderOptions.SetBitmapScalingMode(i, BitmapScalingMode.HighQuality); page.Children.Add(i); foreach (var t in new[] { Look.Text("Nyanshot", 20, Look.Ink, true), Look.Text(T("about.version", Entry.Version), 12, Look.Soft), Look.Text(T("about.credit"), 11.5, Look.Soft) }) { t.HorizontalAlignment = HorizontalAlignment.Center; t.Margin = new Thickness(0, t.FontSize == 11.5 ? 14 : 5, 0, 0); page.Children.Add(t); }
    }

    /// 打勾的方塊：珊瑚色
    class Tick : ToggleButton {
        public Tick(string s, bool on, Action<bool> f) {
            IsChecked = on; HorizontalAlignment = HorizontalAlignment.Left; FocusVisualStyle = null; var h = new StackPanel { Orientation = Orientation.Horizontal, Background = Brushes.Transparent }; var g = new Glyph(null, 13, Brushes.White, 2.8) { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center }; var b = new Border { Width = 17, Height = 17, CornerRadius = new CornerRadius(4.5), BorderThickness = new Thickness(1), Child = g, VerticalAlignment = VerticalAlignment.Center }; h.Children.Add(b); if (s != null) { var t = Look.Text(s, 13, Look.Ink); t.Margin = new Thickness(8, 0, 0, 0); h.Children.Add(t); AutomationProperties.SetName(this, s); }
            Action draw = () => { bool y = IsChecked == true; b.Background = y ? Shape.Coral : Look.Card; b.BorderBrush = IsKeyboardFocused ? Look.Ink : y ? Shape.Coral : Look.Soft; g.Name_ = y ? "check" : null; }; draw(); var c = new ControlTemplate(typeof(ToggleButton)) { VisualTree = new FrameworkElementFactory(typeof(ContentPresenter)) }; Template = c; Content = h; Click += delegate { draw(); f(IsChecked == true); }; IsKeyboardFocusedChanged += delegate { draw(); }; IsEnabledChanged += delegate { h.Opacity = IsEnabled ? 1 : .4; };
        }
        protected override void OnInitialized(EventArgs e) { base.OnInitialized(e); ((UIElement)Content).Opacity = IsEnabled ? 1 : .4; }
    }
}
/// 程式自己的圖示
static class Badge {
    static System.Windows.Media.Imaging.BitmapFrame[] all; public static System.Windows.Media.Imaging.BitmapSource Image(int size) { if (all == null) using (var s = typeof(Badge).Assembly.GetManifestResourceStream("icon.ico")) all = System.Windows.Media.Imaging.BitmapDecoder.Create(s, System.Windows.Media.Imaging.BitmapCreateOptions.None, System.Windows.Media.Imaging.BitmapCacheOption.OnLoad).Frames.ToArray(); return all.OrderBy(f => f.PixelWidth >= size ? f.PixelWidth : 9999 - f.PixelWidth).First(); }
}
