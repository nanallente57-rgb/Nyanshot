using System;
using static Words;
using System.Diagnostics;
using System.Linq;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

/// 長截圖：框住一塊，往下捲就自動接起來。可以自己捲，也可以讓它捲
static class Scroller {
    static ScrollBar bar; static Peek peek; static Roll now; static Rect rect; static Mon mon; static string note; public static bool Running { get { return now != null; } } public static bool Auto { get { return now != null && now.Auto; } }

    public static void Begin(Rect r, Mon m) {
        rect = r; mon = m; note = T("scroll.hint"); bar = new ScrollBar(); bar.Fill(); bar.Appear(m, z => bar.Under(r, m, z)); peek = new Peek(Math.Max(120, Math.Min(r.Height / m.K, m.Work.Height / m.K - 40))); double k = m.K; peek.Appear(m, z => { double x = r.Right + 4 * k + z.Width <= m.Work.Right ? r.Right + 4 * k : r.Left - 4 * k - z.Width >= m.Work.Left ? r.Left - 4 * k - z.Width : r.Right - z.Width - 8 * k; return new Point(x, Math.Max(m.Work.Top, Math.Min(r.Top - 8 * k, m.Work.Bottom - z.Height))); }); peek.Visibility = Visibility.Hidden;
        var d = Dispatcher.CurrentDispatcher; var w = now = new Roll(r, Native.Box(bar)); w.News = (s, n, i) => d.BeginInvoke(new Action(() => { if (now == w) Told(s, n, i); })); w.Over = moved => d.BeginInvoke(new Action(() => { if (now != w) return; if (moved) Done(); else { Halt(); note = T("scroll.byHand"); bar.Fill(); } })); w.Rest = () => d.BeginInvoke(new Action(() => { if (now == w) bar.Fill(); })); w.Broke = e => d.BeginInvoke(new Action(() => { if (now != w) return; Close(); App.Sorry(T("err.scroll"), e.Message); })); w.Go();
    }
    static void Told(Stitch.State s, long n, BitmapSource i) { note = s == Stitch.State.lost ? T("scroll.fast") : s == Stitch.State.full ? T("scroll.full") : n <= (long)rect.Height + 1 ? T("scroll.hint") : (int)rect.Width + " × " + n; if (s == Stitch.State.full) Halt(); if (i != null) { peek.Show_(i); if (n > (long)rect.Height + 1) peek.Visibility = Visibility.Visible; } bar.Fill(); }
    public static void Toggle() {
        if (now == null) return; if (now.Auto) { Halt(); return; } var c = new Point(rect.X + rect.Width / 2, rect.Y + rect.Height / 2); var under = Native.Windows().FirstOrDefault(x => x.Box.Contains(c)); if (under != null) Native.SetForegroundWindow(under.H);
        if (!now.Inside) Native.SetCursorPos((int)c.X, (int)c.Y); note = now.Length > (long)rect.Height + 1 ? (int)rect.Width + " × " + now.Length : T("scroll.hint"); now.Auto = true; App.Keys.Esc(Halt); bar.Fill();
    }
    static void Halt() { if (now == null || !now.Auto) return; now.Auto = false; App.Keys.Esc(null); bar.Fill(); }
    /// 自動捲的時候只是停下；什麼都還沒接到才取消
    public static void Escape() { if (now == null) return; if (now.Auto) Halt(); else if (now.Length <= (long)rect.Height + 1) Cancel(); }
    static Roll Close() { var w = now; Halt(); now = null; w.Stop(); if (bar != null) bar.Close(); if (peek != null) peek.Close(); bar = null; peek = null; Picker.Release(); return w; }
    public static void Cancel() { if (now != null) Close(); }
    public static void Done() { if (now == null) return; var m = mon; var w = Close(); Movie.Run(() => { w.Wait(); return w.End(); }, i => { if (i == null) { App.Sorry(T("err.scroll"), T("err.empty")); return; } Shot.Click(); App.Give(i, m); }, e => App.Sorry(T("err.scroll"), e.Message)); }

    class ScrollBar : Hud {
        /// 留給最長的那一句，換句子時整條才不會跳
        static double Room() { Func<string, double, double> w = (k, s) => { var t = Look.Text(T("scroll." + k), s, Brushes.White); t.FontFamily = Words.Font; t.Measure(new Size(2000, 100)); return t.DesiredSize.Width; }; return Math.Max(new[] { "hint", "fast", "full", "byHand" }.Max(k => w(k, 12.5)), new[] { "how", "paused" }.Max(k => w(k, 11))) + 14; } double room;
        public void Fill() {
            if (room == 0) room = Room(); Line.Children.Clear(); Line.Children.Add(Small("close", T("discard"), Cancel)); var v = new StackPanel { Width = room, Margin = new Thickness(2, 0, 6, 0), VerticalAlignment = VerticalAlignment.Center }; var t = Look.Text(note, 12.5, White); t.HorizontalAlignment = HorizontalAlignment.Center; v.Children.Add(t); bool y = Auto, p = y && now.Paused;
            if (y) { var s = Look.Text(T(p ? "scroll.paused" : "scroll.how"), 11, p ? Shape.Coral : Pale); s.HorizontalAlignment = HorizontalAlignment.Center; v.Children.Add(s); } var h = new Grid { Height = 34 }; h.Children.Add(v); Line.Children.Add(h); var a = Big(T(y ? "scroll.halt" : "scroll.auto"), y ? "pause" : "scroll", Toggle, false); a.Margin = new Thickness(0, 0, 6, 0); Line.Children.Add(a); Line.Children.Add(Big(T("scroll.done"), "check", Done));
        }
    }
    /// 旁邊的小預覽，永遠看得到最新接上的那一段
    class Peek : Ghost {
        readonly Image i = new Image { Width = 124, Stretch = Stretch.Uniform, VerticalAlignment = VerticalAlignment.Bottom, HorizontalAlignment = HorizontalAlignment.Left }; public Peek(double high) { Through = true; RenderOptions.SetBitmapScalingMode(i, BitmapScalingMode.HighQuality); Content = new Border { Margin = new Thickness(8), Padding = new Thickness(6), Height = high, CornerRadius = new CornerRadius(12), Background = Shape.Fill("#F2262629"), BorderBrush = Shape.Grey(1, .14), BorderThickness = new Thickness(1), Child = new Grid { Width = 124, ClipToBounds = true, Children = { i } } }; }
        public void Show_(BitmapSource b) { i.Source = b; i.Height = 124.0 * b.PixelHeight / b.PixelWidth; i.VerticalAlignment = i.Height > ((FrameworkElement)i.Parent).ActualHeight ? VerticalAlignment.Bottom : VerticalAlignment.Top; }
    }
}

/// 拍、接、捲都在同一條執行緒上輪流做，捲的速度才不會超過接的速度
class Roll {
    readonly Rect rect, bar; readonly Stitch glue; volatile bool stop, auto, paused; long length; Thread thread; public bool Auto { get { return auto; } set { paused = false; auto = value; } } public bool Paused { get { return paused; } } public long Length { get { return Interlocked.Read(ref length); } }
    public Action<Stitch.State, long, BitmapSource> News = (s, n, i) => { }; public Action<bool> Over = b => { }; public Action Rest = () => { }; public Action<Exception> Broke = e => { };
    public Roll(Rect r, Rect b) { rect = r; bar = b; glue = new Stitch((int)r.Width, (int)r.Height); }
    public bool Inside { get { var p = Native.Cursor(); return rect.Contains(p) && !bar.Contains(p); } }
    public void Go() { thread = new Thread(Work) { IsBackground = true, Name = "scroll" }; thread.Start(); } public void Stop() { stop = true; } public void Wait() { if (thread != null) thread.Join(); } public BitmapSource End() { return glue.End(); }
    void Work() {
        try {
            Thread.Sleep(80); var clock = Stopwatch.StartNew(); long shown = -1000, sent = 0, grew = 0, first = 0; bool was = false, rolled = false, told = false; int miss = 0; double k = Native.Dpi(new Point(rect.X + rect.Width / 2, rect.Y + rect.Height / 2)); int notch = rect.Height / k < 320 ? 40 : 120;
            using (var film = new Shot.Film(rect)) while (true) {
                bool last = stop; long t = clock.ElapsedMilliseconds; film.Take(); var d = new byte[film.W * film.H * 4]; System.Runtime.InteropServices.Marshal.Copy(film.Bits, d, 0, d.Length); long old = glue.Length; var s = glue.Add(d); long n = glue.Length; Interlocked.Exchange(ref length, n);
                if (s == Stitch.State.lost) { if (++miss == 6) { News(s, n, null); told = true; } } else { bool back = told && miss >= 6; miss = 0; if (n != old) grew = t; if (s != Stitch.State.still || back) if (s == Stitch.State.full && !was || t - shown > 120 || back) { shown = t; told = false; News(s, n, glue.Tail(1600)); } was = s == Stitch.State.full; }
                if (last || stop) break;
                if (!auto) rolled = false; else {
                    if (!rolled) { rolled = true; grew = clock.ElapsedMilliseconds; first = n; sent = 0; } bool inside = Inside; if (inside == paused) { paused = !inside; grew = clock.ElapsedMilliseconds; Rest(); }
                    if (inside) { long c = clock.ElapsedMilliseconds; if (miss == 0 && c - sent > (notch == 120 ? 110 : 45)) { Native.Wheel(notch); sent = c; } if (c - grew > 1800) { auto = false; Over(n > first || n > film.H); rolled = false; } }   // 對得上才繼續捲；捲不動了就是到底了
                } Thread.Sleep((int)Math.Max(4, 28 - (clock.ElapsedMilliseconds - t)));
            }
        } catch (Exception e) { if (!stop) Broke(e); }
    }
}
