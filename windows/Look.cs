using System;
using static Words;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;

/// 跟著系統深淺色的幾個顏色
static class Look {
    public static bool Dark; public static Brush Back, Mist, Ink, Soft, Hot, Rule, Card;
    public static void Refresh() { Dark = Native.DarkMode; Back = Shape.Fill(Dark ? "#FF2B2B2E" : "#FFFBFBFC"); Mist = Shape.Fill(Dark ? "#992B2B2E" : "#99FBFBFC"); Card = Shape.Fill(Dark ? "#FF38383C" : "#FFFFFFFF"); Ink = Shape.Grey(Dark ? 1 : .11, Dark ? .93 : 1); Soft = Shape.Grey(Dark ? 1 : .1, Dark ? .6 : .58); Hot = Shape.Grey(Dark ? 1 : 0, Dark ? .1 : .06); Rule = Shape.Grey(Dark ? 1 : 0, .11); }
    /// 系統設定裡關掉動畫的話，就不滑來滑去
    public static bool Still { get { return !SystemParameters.ClientAreaAnimation; } }
    public static TextBlock Text(string s, double size, Brush b, bool bold = false) { return new TextBlock { Text = s, FontSize = size, Foreground = b, FontWeight = bold ? FontWeights.SemiBold : FontWeights.Normal, VerticalAlignment = VerticalAlignment.Center }; }
}

/// 浮在畫面上的小東西都從這裡來：沒有外框、不搶鍵盤、截圖和錄影拍不到。位置一律用螢幕像素
class Ghost : Window {
    protected bool Seen, Through;
    public Ghost() {
        WindowStyle = WindowStyle.None; AllowsTransparency = true; Background = Brushes.Transparent; ShowInTaskbar = false; ShowActivated = false; Topmost = true; ResizeMode = ResizeMode.NoResize; UseLayoutRounding = true; SizeToContent = SizeToContent.WidthAndHeight; FontFamily = Words.Font; FontSize = 13; Title = "Nyanshot"; Focusable = false;
        SourceInitialized += delegate { Native.NoMenu(this); Native.Style(this, true, Through); if (!Seen) Native.Unseen(this); var h = Native.Handle(this); if (!Seen) Native.Ghosts.Add(h); Closed += delegate { Native.Ghosts.Remove(h); }; };
    }
    public double K { get { var s = PresentationSource.FromVisual(this); return s == null ? 1 : s.CompositionTarget.TransformToDevice.M11; } }
    /// 先在那個螢幕上量好大小，再放到定位，最後才露出來
    public void Appear(Mon m, Func<Size, Point> where) {
        Opacity = 0; Native.Move(this, m.Work.X + 8, m.Work.Y + 8); Show(); UpdateLayout(); Settle(where); Opacity = 1; Native.Raise(this);
    }
    public void Settle(Func<Size, Point> where) { UpdateLayout(); var p = where(Native.Box(this).Size); Native.Move(this, p.X, p.Y); }
}

/// 點外面就關掉的選單。Windows 11 用系統自己的毛玻璃、圓角和影子；舊一點的用實色
class Flyout : Window {
    bool closing; protected readonly StackPanel Rows = new StackPanel();
    public Flyout(double width) {
        Look.Refresh(); WindowStyle = WindowStyle.None; ShowInTaskbar = false; Topmost = true; ResizeMode = ResizeMode.NoResize; SizeToContent = SizeToContent.WidthAndHeight; UseLayoutRounding = true; FontFamily = Words.Font; FontSize = 13; Title = "Nyanshot"; Background = Look.Back;
        var body = new Border { Padding = new Thickness(5), Child = Rows, BorderBrush = Look.Rule, BorderThickness = new Thickness(1) }; if (width > 0) body.MinWidth = width; Content = body; SourceInitialized += delegate { Native.Style(this, false, false); Native.Unseen(this); if (Native.Glass(this, Look.Dark)) { Background = Look.Mist; body.BorderThickness = new Thickness(0); body.Padding = new Thickness(6); } };
        Closing += delegate { closing = true; }; PreviewKeyDown += (s, e) => { if (e.Key == Key.Escape) Away(); else if (e.Key == Key.Down || e.Key == Key.Up) { var o = Keyboard.FocusedElement as UIElement; if (o != null) o.MoveFocus(new TraversalRequest(e.Key == Key.Down ? FocusNavigationDirection.Next : FocusNavigationDirection.Previous)); e.Handled = true; } };
    }
    public Flyout Add(UIElement e) { Rows.Children.Add(e); return this; }
    public Flyout Line() { return Add(new Border { Height = 1, Background = Look.Rule, Margin = new Thickness(9, 4, 9, 4) }); }
    /// check：null＝沒有打勾的項目，不用留位置
    public Flyout Item(string s, string hint, Action a, bool on = true, bool? check = null, string icon = null) { return Add(new Row(s, hint, () => { Away(); a(); }, check, icon) { IsEnabled = on }); }
    public void Away() { if (!closing) { closing = true; Close(); } }
    /// p 是螢幕像素；up＝往上長（從工作列打開時）
    public void Open(Point p, bool up = false) {
        ShowActivated = true; var m = Mon.At(p); Native.Cloak(this, true); Native.Move(this, m.Work.X + 8, m.Work.Y + 8); Show(); UpdateLayout(); var z = Native.Box(this).Size; double e = 6 * m.K, x = up ? p.X - z.Width / 2 : p.X, y = up ? p.Y - z.Height - e : p.Y;
        Native.Move(this, Math.Max(m.Work.Left + e, Math.Min(x, m.Work.Right - z.Width - e)), Math.Max(m.Work.Top + e, Math.Min(y, m.Work.Bottom - z.Height - e))); Native.Cloak(this, false); Activate(); Native.SetForegroundWindow(Native.Handle(this)); Deactivated += delegate { Dispatcher.BeginInvoke(new Action(Away)); };
    }
}
/// 選單的一列
class Row : ButtonBase {
    public Row(string s, string hint, Action a, bool? check = null, string icon = null) {
        var d = new DockPanel { LastChildFill = true, Margin = new Thickness(check == null ? 10 : 7, 0, 10, 0) }; if (check != null) d.Children.Add(new Glyph(check.Value ? "check" : null, 15, Look.Ink, 2.4) { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 7, 0) });
        if (icon != null) d.Children.Add(new Glyph(Icons.Has(icon) ? icon : null, 18, Look.Ink, 1.6) { Margin = new Thickness(0, 0, 10, 0), VerticalAlignment = VerticalAlignment.Center }); if (!string.IsNullOrEmpty(hint)) { var h = Look.Text(hint, 12, Look.Soft); h.Margin = new Thickness(22, 0, 0, 0); DockPanel.SetDock(h, Dock.Right); d.Children.Add(h); }
        var t = Look.Text(s, 13, Look.Ink); t.TextTrimming = TextTrimming.CharacterEllipsis; d.Children.Add(t); Plain(this, d, 30, 5); AutomationProperties.SetName(this, s); Click += delegate { a(); };
    }
    /// 把系統按鈕的外觀換成：平常透明、滑過去有底色
    public static void Plain(ButtonBase b, FrameworkElement content, double height, double round, Brush back = null, Brush hot = null) {
        var t = new ControlTemplate(b.GetType()); var f = new FrameworkElementFactory(typeof(Border), "b"); f.SetValue(Border.CornerRadiusProperty, new CornerRadius(round)); f.SetValue(Border.BackgroundProperty, back ?? Brushes.Transparent); f.AppendChild(new FrameworkElementFactory(typeof(ContentPresenter))); t.VisualTree = f;
        foreach (var p in new[] { UIElement.IsMouseOverProperty, UIElement.IsKeyboardFocusedProperty }) { var g = new Trigger { Property = p, Value = true }; g.Setters.Add(new Setter(Border.BackgroundProperty, hot ?? Look.Hot, "b")); t.Triggers.Add(g); } var off = new Trigger { Property = UIElement.IsEnabledProperty, Value = false }; off.Setters.Add(new Setter(UIElement.OpacityProperty, .4)); t.Triggers.Add(off);
        var down = new Trigger { Property = ButtonBase.IsPressedProperty, Value = true }; down.Setters.Add(new Setter(UIElement.OpacityProperty, .75)); t.Triggers.Add(down); b.Template = t; b.Content = content; if (height > 0) b.Height = height; b.FocusVisualStyle = null; b.HorizontalContentAlignment = HorizontalAlignment.Stretch;
    }
}
/// 一般的小按鈕
class Pick : ButtonBase { public Pick(FrameworkElement c, string name, Action a, double round = 9, Brush back = null, Brush hot = null) { Row.Plain(this, c, 0, round, back, hot); if (name != null) { ToolTip = name; AutomationProperties.SetName(this, name); } Click += delegate { a(); }; } }

/// 深色的小面板：框選的控制列、錄影列、長截圖列都用它
class Hud : Ghost {
    protected readonly StackPanel Line = new StackPanel { Orientation = Orientation.Horizontal }; public static readonly Brush White = Shape.Grey(1, .95), Pale = Shape.Grey(1, .7), Over = Shape.Grey(1, .13), Grey = Shape.Grey(1, .2), CoralHot = Shape.Fill("#FFFF8B6D");
    public Hud(double round = 14) { Content = new Border { Margin = new Thickness(10, 6, 10, 14), CornerRadius = new CornerRadius(round), Background = Shape.Fill("#F2262629"), BorderBrush = Shape.Grey(1, .14), BorderThickness = new Thickness(1), Padding = new Thickness(6), Child = Line, Effect = new DropShadowEffect { BlurRadius = 12, ShadowDepth = 3, Direction = 270, Opacity = .4 } }; PreviewKeyDown += (s, e) => { if (e.Key == Key.Escape) { e.Handled = true; if (Picker.Held) Picker.Escape(); else Picker.Cancel(); } }; }
    /// 放在框的下面；放不下就放上面，再不行放在框裡。r 是螢幕像素
    public Point Under(Rect r, Mon m, Size z) {
        double k = m.K, gap = 6 * k, top = m.Work.Top + 4 * k, low = m.Work.Bottom - 4 * k, y = r.Bottom + gap + z.Height <= low ? r.Bottom + gap : r.Top - gap - z.Height >= top ? r.Top - gap - z.Height : r.Bottom - 10 * k - z.Height; return new Point(Math.Max(m.Area.Left + 4, Math.Min(r.X + r.Width / 2 - z.Width / 2, m.Area.Right - z.Width - 4)), Math.Max(top, Math.Min(y, low - z.Height)));
    }
    public static UIElement Split() { return new Border { Width = 1, Height = 30, Background = Shape.Grey(1, .15), Margin = new Thickness(5, 0, 5, 0), VerticalAlignment = VerticalAlignment.Center }; }
    /// 上面圖示、下面名字
    public static Pick Button(string icon, string name, Action a, bool on = false, Brush ink = null) { var b = on ? Shape.Coral : ink ?? White; var v = new StackPanel { MinWidth = 46, Margin = new Thickness(4, 6, 4, 5) }; v.Children.Add(new Glyph(icon, 21, b, 1.7) { HorizontalAlignment = HorizontalAlignment.Center }); var t = Look.Text(name, 10.5, b); t.HorizontalAlignment = HorizontalAlignment.Center; t.Margin = new Thickness(0, 3, 0, 0); v.Children.Add(t); return new Pick(v, name, a, 8, null, Over) { ToolTip = null, Focusable = false }; }
    /// 膠囊形的大按鈕
    public static Pick Big(string name, string icon, Action a, bool coral = true) { var h = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(14, 0, 14, 0), Height = 32 }; if (icon != null) h.Children.Add(new Glyph(icon, 17, Brushes.White, 2.1) { Margin = new Thickness(-2, 0, 5, 0), VerticalAlignment = VerticalAlignment.Center }); h.Children.Add(Look.Text(name, 13, Brushes.White, true)); return new Pick(h, name, a, 16, coral ? Shape.Coral : Grey, coral ? CoralHot : Shape.Grey(1, .3)) { VerticalAlignment = VerticalAlignment.Center, ToolTip = null, Focusable = false }; }
    public static Pick Small(string icon, string name, Action a) { return new Pick(new Border { Width = 32, Height = 30, Child = new Glyph(icon, 19, White, 1.9) { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center } }, name, a, 8, null, Over) { VerticalAlignment = VerticalAlignment.Center, Focusable = false }; }
}
