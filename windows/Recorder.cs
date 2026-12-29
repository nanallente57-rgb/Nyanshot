using System;
using static Words;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;

/// 錄影：一條執行緒專門拍畫面、壓縮；聲音各自一條，都加進同一條時間線
static class Recorder {
    static Session now; static RecordBar bar; static Rect rect; static Mon mon; static DispatcherTimer tick; public static bool Running { get { return now != null; } } public static bool Paused { get { return now != null && now.Paused; } } public static string Clock { get; private set; } public static event Action Changed = delegate { };

    public static void Begin(Rect r, Mon m) { rect = r; mon = m; Start(); }
    static void Start() {
        Clock = "0:00"; bool gif = Prefs.On("gif"); if (bar == null) { bar = new RecordBar(); bar.Appear(mon, z => bar.Under(rect, mon, z)); }
        var s = new Session(rect, gif ? 30 : Prefs.Int("fps") == 60 ? 60 : 30, Prefs.On("half") && mon.K > 1 ? 1 / mon.K : 1, !gif && Prefs.On("mic"), !gif && Prefs.On("audio"), Prefs.On("recCursor"), Prefs.On("clicks")); now = s; var d = Dispatcher.CurrentDispatcher;
        s.Broke = e => d.BeginInvoke(new Action(() => { if (now != s) return; if (s.Began) Stop(); else { Close(); App.Sorry(T("err.record"), e.Message); } })); s.Deaf = () => d.BeginInvoke(new Action(() => { Prefs.Set("mic", false); App.Sorry(T("err.mic"), T("err.micSay")); }));
        s.Go(); tick = new DispatcherTimer { Interval = TimeSpan.FromSeconds(.25) }; tick.Tick += delegate { Show(); }; tick.Start(); bar.Fill(); Changed();
    }
    static void Show() { if (now == null) return; int n = (int)now.Seconds; string s = n >= 3600 ? n / 3600 + ":" + (n / 60 % 60).ToString("00") + ":" + (n % 60).ToString("00") : n / 60 + ":" + (n % 60).ToString("00"); if (s != Clock) { Clock = s; bar.Tell(); Changed(); } }
    public static void Toggle() { if (now == null) return; now.Pause(!now.Paused); Show(); bar.Fill(); Changed(); }
    static void Close() { if (tick != null) tick.Stop(); tick = null; now = null; if (bar != null) { bar.Close(); bar = null; } Picker.Release(); Changed(); }
    public static void Stop(Action then = null) {
        if (now == null) return; var s = now; var m = mon; bool gif = Prefs.On("gif"); Close();
        Movie.Run(() => { string f = s.Finish(); var i = Movie.Stills(f, new[] { 0.0 }, 480); return Tuple.Create(f, Movie.Length(f), i.Count > 0 ? i[0] : null); }, r => {
            var t = new Item(r.Item1, Kind.video) { Home = m, Seconds = r.Item2, Thumb = r.Item3 }; if (then != null) { if (!Prefs.On("save.rec")) t.Save(); else App.Deliver(t); then(); return; } if (!gif) { App.Deliver(t); return; }
            var c = Shelf.Add(t); c.Busy = T("rec.toGif"); Movie.Gif(t, g => { Shelf.Shut(c, false); App.Deliver(g); }, e => { c.Busy = null; App.Sorry(T("err.gifKept"), e.Message); });
        }, e => { App.Sorry(T("err.recorded"), e.Message); if (then != null) then(); });
    }
    public static void Again() { if (now == null) return; var s = now; now = null; if (tick != null) tick.Stop(); s.Toss(); Start(); }
    public static void Toss() { if (now == null) return; var s = now; Close(); s.Toss(); }

    /// 錄影中的控制列
    class RecordBar : Hud {
        TextBlock clock; public void Tell() { if (clock != null) clock.Text = Clock; }
        public void Fill() {
            Line.Children.Clear(); clock = Look.Text(Clock, 13.5, System.Windows.Media.Brushes.White, true); clock.MinWidth = 34; System.Windows.Documents.Typography.SetNumeralAlignment(clock, FontNumeralAlignment.Tabular); var h = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(13, 0, 11, 0), Height = 30 }; h.Children.Add(new Border { Width = 11, Height = 11, CornerRadius = new CornerRadius(3), Background = System.Windows.Media.Brushes.White, Margin = new Thickness(0, 0, 8, 0), VerticalAlignment = VerticalAlignment.Center }); h.Children.Add(clock);
            Line.Children.Add(new Pick(h, T("stop"), () => Stop(), 15, Shape.Coral, CoralHot) { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(1, 0, 5, 0), Focusable = false }); Line.Children.Add(Small(Paused ? "play" : "pause", T(Paused ? "rec.resume" : "rec.pause"), Toggle)); Line.Children.Add(Small("again", T("rec.again"), Again)); Line.Children.Add(Small("trash", T("discard"), Toss));
        }
    }
}

/// 錄一段
class Session {
    readonly Rect from; readonly int fps, w, h; readonly bool mic, audio, cursor, clicks; readonly string path = Item.Fresh(T("file.record"), "mp4"); Thread thread; volatile bool stop, toss; volatile int state; public bool Paused { get { return state == 1; } } public volatile bool Began; Exception wrong; long start, lost, held; readonly object gate = new object(); public Action<Exception> Broke = e => { }; public Action Deaf = () => { };
    [DllImport("winmm.dll")] static extern int timeBeginPeriod(int n); [DllImport("winmm.dll")] static extern int timeEndPeriod(int n);
    public Session(Rect r, int f, double k, bool m, bool a, bool c, bool l) {
        from = r; fps = f; mic = m; audio = a; cursor = c; clicks = l; k = Math.Min(k, Math.Min(4096 / Math.Max(r.Width, r.Height), Math.Sqrt(4096.0 * 2304 / (r.Width * r.Height)))); w = Math.Max(64, (int)(r.Width * k) / 2 * 2); h = Math.Max(64, (int)(r.Height * k) / 2 * 2);   // 編碼器只收偶數，也有大小上限
        if (k >= 1 && (w != (int)r.Width || h != (int)r.Height) && r.Width >= 64 && r.Height >= 64) from = new Rect(r.X, r.Y, w, h);
    }
    /// 錄了多久，不含暫停；千萬分之一秒
    long Time { get { lock (gate) { if (start == 0) return 0; return (Paused ? held : Ear.Clock) - start - lost; } } } public double Seconds { get { return Time / 1e7; } }
    public void Pause(bool y) { lock (gate) { if (start == 0 || y == Paused) return; if (y) { held = Ear.Clock; state = 1; } else { lost += Ear.Clock - held; state = 0; } } }
    public void Go() { thread = new Thread(Work) { IsBackground = true, Priority = ThreadPriority.AboveNormal, Name = "record" }; thread.SetApartmentState(ApartmentState.MTA); thread.Start(); }
    void Work() {
        var ears = new List<Ear>(); timeBeginPeriod(1);
        try {
            Thread.Sleep(60); var mix = new Mix(); Func<long, long> when = q => { lock (gate) { return Paused ? -1 : q - start - lost; } }; if (audio) { var e = Ear.Open(true, mix, when); if (e != null) ears.Add(e); } if (mic) { var e = Ear.Open(false, mix, when); if (e != null) ears.Add(e); else Deaf(); }
            using (var film = new Shot.Film(from, w, h)) using (var tape = new MF.Tape(path, w, h, fps, ears.Count > 0)) {
                var d = new byte[w * h * 3 / 2]; long n = 0, one = 10000000 / fps, last = -1, heard = 0; lock (gate) start = Ear.Clock; foreach (var e in ears) e.Start(); Began = true; double glow = 0; var tap = new Point();
                while (!stop) {
                    if (Paused) { Thread.Sleep(10); continue; } long t = Time, due = n * one; if (t < due) { Thread.Sleep(Math.Max(1, (int)((due - t) / 10000))); continue; }
                    using (var p = cursor ? Shot.Pointer.Now() : null) { if (clicks && cursor) { if (Native.Pressed) { glow = 1; tap = Native.Cursor(); } else glow = Math.Max(0, glow - 1.0 / fps / .3); } film.Take(null); if (glow > 0) film.Ring(Native.Pressed ? Native.Cursor() : tap, glow); if (p != null) film.Add(p); }
                    MF.ToNV12(film.Bits, w, h, d); if (due <= last) due = last + 1; tape.Frame(d, due, one); last = due; n = Math.Max(n + 1, t / one); if (ears.Count > 0) heard = mix.Flow(tape, heard, t - 3000000);   // 來不及的格子跳過，時間才不會越拖越長
                }
                foreach (var e in ears) e.Stop(); long end = Time; if (toss) return; if (last < 0) { film.Take(null); MF.ToNV12(film.Bits, w, h, d); tape.Frame(d, 0, one); } else if (end - last > one) tape.Frame(d, end - one, one); if (ears.Count > 0) mix.Flow(tape, heard, end); tape.End();
            }
        } catch (Exception e) { wrong = e; if (!stop) Broke(e); } finally { foreach (var e in ears) e.Stop(); timeEndPeriod(1); if (toss) try { Directory.Delete(Path.GetDirectoryName(path), true); } catch (IOException) { } }
    }
    public string Finish() { stop = true; thread.Join(); if (wrong != null) throw new InvalidOperationException(wrong.Message, wrong); return path; }
    public void Toss() { toss = stop = true; }
}

/// 幾個聲音來源加在一起。位置是從開始錄算起的第幾個取樣
class Mix {
    const int Most = 48000 * 6; readonly int[] ring = new int[Most * 2]; long done; readonly object gate = new object();
    public void Add(IntPtr p, int n, long at) { lock (gate) unsafe { short* s = (short*)p; for (int i = 0; i < n; i++) { long k = at + i; if (k < done || k >= done + Most) continue; int z = (int)(k % Most) * 2; if (s != null) { ring[z] += s[i * 2]; ring[z + 1] += s[i * 2 + 1]; } } } }
    /// 把到 until（千萬分之一秒）為止的寫出去；沒有聲音的地方就是安靜
    public long Flow(MF.Tape t, long from, long until) {
        long to = until * 48 / 10000; while (from < to) { int n = (int)Math.Min(4800, to - from); var b = new byte[n * 4]; lock (gate) { for (int i = 0; i < n; i++) { int z = (int)((from + i) % Most) * 2; for (int c = 0; c < 2; c++) { int v = Math.Max(-32768, Math.Min(32767, ring[z + c])); ring[z + c] = 0; b[i * 4 + c * 2] = (byte)v; b[i * 4 + c * 2 + 1] = (byte)(v >> 8); } } done = from + n; } t.Sound(b, b.Length, from * 10000 / 48); from += n; } return from;
    }
}

/// 收一個聲音來源：電腦正在放的，或麥克風（WASAPI）
class Ear {
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Devices { }
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IDevices { void _0(); [PreserveSig] int Default(int flow, int role, out IDevice d); }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IDevice { [PreserveSig] int Activate(ref Guid i, int c, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
    [ComImport, Guid("1CB9AD4C-DBFA-4c32-B178-C2F568A703B2"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IClient { [PreserveSig] int Initialize(int mode, uint flags, long buffer, long period, [In] byte[] format, IntPtr session); void _1(); void _2(); void _3(); void _4(); void _5(); void _6(); [PreserveSig] int Start(); [PreserveSig] int Stop(); void _9(); void _10(); [PreserveSig] int GetService(ref Guid i, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
    [ComImport, Guid("C8ADBD64-E71E-48a0-A4DE-185C395CD317"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface ICapture { [PreserveSig] int GetBuffer(out IntPtr d, out int n, out int flags, out long pos, out long time); [PreserveSig] int ReleaseBuffer(int n); [PreserveSig] int GetNextPacketSize(out int n); }
    [DllImport("kernel32.dll")] static extern bool QueryPerformanceCounter(out long n); [DllImport("kernel32.dll")] static extern bool QueryPerformanceFrequency(out long n); static readonly long hz = Hz(); static long Hz() { long n; QueryPerformanceFrequency(out n); return n; }
    /// 和聲音裝置用同一個時鐘，千萬分之一秒
    public static long Clock { get { long n; QueryPerformanceCounter(out n); return (long)(n * (1e7 / hz)); } }
    IClient client; ICapture capture; Mix mix; Func<long, long> when; Thread thread; volatile bool stop; long next = -1;
    /// 沒有裝置，或沒有權限：回 null
    public static Ear Open(bool loop, Mix m, Func<long, long> f) {
        try {
            IDevice d; if (((IDevices)new Devices()).Default(loop ? 0 : 1, 0, out d) != 0 || d == null) return null; object o; var i = typeof(IClient).GUID; if (d.Activate(ref i, 23, IntPtr.Zero, out o) != 0) return null; var c = (IClient)o;
            var wave = new byte[] { 1, 0, 2, 0, 0x80, 0xBB, 0, 0, 0, 0xEE, 2, 0, 4, 0, 16, 0, 0, 0 }; if (c.Initialize(0, 0x88000000u | (loop ? 0x20000u : 0), 5000000, 0, wave, IntPtr.Zero) != 0) return null;   // 48k、雙聲道、16 位元，不合的請系統轉
            i = typeof(ICapture).GUID; if (c.GetService(ref i, out o) != 0) return null; return new Ear { client = c, capture = (ICapture)o, mix = m, when = f };
        } catch (COMException) { return null; } catch (InvalidCastException) { return null; }
    }
    public void Start() { thread = new Thread(Work) { IsBackground = true, Priority = ThreadPriority.AboveNormal, Name = "sound" }; thread.SetApartmentState(ApartmentState.MTA); thread.Start(); }
    void Work() {
        if (client.Start() != 0) return; while (true) {
            int n; bool last = stop; while (capture.GetNextPacketSize(out n) == 0 && n > 0) {
                IntPtr p; int k, flags; long pos, time; if (capture.GetBuffer(out p, out k, out flags, out pos, out time) != 0) break; long t = when((flags & 4) != 0 || time == 0 ? Clock - k * 10000L / 48 : time);
                if (t < 0) next = -1; else { long at = t * 48 / 10000; if (next < 0 || Math.Abs(at - next) > 2400) next = at; mix.Add((flags & 2) != 0 ? IntPtr.Zero : p, k, next); next += k; } capture.ReleaseBuffer(k);   // 差不到 50 毫秒的接在一起，才不會有雜音
            }
            if (last) break; Thread.Sleep(8);
        } client.Stop();
    }
    public void Stop() { if (stop) return; stop = true; if (thread != null) thread.Join(1000); }
}

/// 剪頭尾：上面播放，下面一排縮圖，拉兩邊
class Trimmer : Window {
    public static readonly List<Trimmer> All = new List<Trimmer>(); public readonly Item Item; readonly MediaElement view = new MediaElement { LoadedBehavior = MediaState.Manual, UnloadedBehavior = MediaState.Close, ScrubbingEnabled = true, Stretch = System.Windows.Media.Stretch.Uniform }; readonly Image still = new Image { Stretch = System.Windows.Media.Stretch.Uniform }; readonly Strip strip; readonly DispatcherTimer tick = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(30) }; bool playing, over; Pick play; readonly DockPanel low = new DockPanel { Height = 76, Margin = new Thickness(12, 0, 12, 0) };
    public static void Open(Item t) { var w = new Trimmer(t); All.Add(w); w.Begin(); }
    Trimmer(Item t) {
        Item = t; Look.Refresh(); Title = T("trim"); FontFamily = Words.Font; FontSize = 13; Background = Look.Back; Icon = Badge.Image(64); MinWidth = 560; MinHeight = 380; UseLayoutRounding = true; strip = new Strip(Math.Max(.1, t.Seconds)) { Moved = x => { Hold(); Seek(x); } }; still.Source = t.Thumb; string file = t.File;
        var g = new Grid { Background = System.Windows.Media.Brushes.Black }; g.Children.Add(still); g.Children.Add(view); var d = new DockPanel(); DockPanel.SetDock(low, Dock.Bottom); d.Children.Add(low); d.Children.Add(g); Content = d; play = new Pick(new Border { Width = 40, Height = 44, Child = new Glyph("play", 24, Look.Ink) { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center } }, T("trim.play"), Toggle) { VerticalAlignment = VerticalAlignment.Center, Focusable = false }; DockPanel.SetDock(play, Dock.Left); low.Children.Add(play);
        var ok = new Pick(new Border { Height = 32, Child = Pad(Look.Text(T("trim.done"), 13, System.Windows.Media.Brushes.White, true)) }, T("trim.done"), Cut, 8, Shape.Coral, Hud.CoralHot) { VerticalAlignment = VerticalAlignment.Center, ToolTip = null, Focusable = false }; DockPanel.SetDock(ok, Dock.Right); low.Children.Add(ok); strip.Margin = new Thickness(10, 0, 14, 0); low.Children.Add(strip);
        view.MediaFailed += delegate { view.Visibility = Visibility.Collapsed; play.IsEnabled = false; }; view.MediaOpened += delegate { still.Visibility = Visibility.Hidden; }; SourceInitialized += delegate { Native.DarkTitle(this, Look.Dark); }; tick.Tick += delegate { double p = view.Position.TotalSeconds; if (p >= strip.To) { Hold(); Seek(strip.From); return; } strip.At = p; };
        PreviewKeyDown += (s, e) => { if (e.Key == System.Windows.Input.Key.Space) { Toggle(); e.Handled = true; } else if (e.Key == System.Windows.Input.Key.Enter) { Cut(); e.Handled = true; } else if (e.Key == System.Windows.Input.Key.Escape) { Close(); e.Handled = true; } }; Closed += delegate { tick.Stop(); view.Close(); All.Remove(this); if (!over) Shelf.Add(Item); };
        Movie.Run(() => Movie.Stills(file, Enumerable.Range(0, 10).Select(i => (i + .5) * strip.Long / 10), 160), l => strip.Pictures = l, e => { }); view.Source = new Uri(file);
    }
    static UIElement Pad(TextBlock t) { t.Margin = new Thickness(18, 0, 18, 1); return t; }
    void Begin() {
        var m = Item.Home; double s = m.K, a = Item.Thumb == null ? .6 : Item.Thumb.PixelHeight / (double)Item.Thumb.PixelWidth, w = Math.Min(m.Work.Width * .6, m.Work.Height * .6 / a), h = w * a; w = Math.Max(620 * s, w); h = Math.Max(300 * s, h) + 116 * s; Native.Move(this, m.Work.X + 8, m.Work.Y + 8); Native.Cloak(this, true); Show(); Native.Place(this, new Rect(m.Work.X + (m.Work.Width - w) / 2, m.Work.Y + (m.Work.Height - h) / 2, w, h)); Native.Cloak(this, false); Activate(); Native.SetForegroundWindow(Native.Handle(this)); view.Play(); view.Pause();
    }
    DateTime soon; void Seek(double x) { strip.At = x; if ((DateTime.UtcNow - soon).TotalMilliseconds < 60) return; soon = DateTime.UtcNow; view.Position = TimeSpan.FromSeconds(x); }
    void Hold() { if (!playing) return; playing = false; view.Pause(); tick.Stop(); ((Glyph)((Border)play.Content).Child).Name_ = "play"; }
    void Toggle() { if (!play.IsEnabled) return; if (playing) { Hold(); return; } playing = true; if (strip.At < strip.From || strip.At >= strip.To - .05) strip.At = strip.From; view.Position = TimeSpan.FromSeconds(strip.At); view.Play(); tick.Start(); ((Glyph)((Border)play.Content).Child).Name_ = "pause"; }
    void Cut() {
        double a = strip.From, b = strip.To; var t = Item; if (a <= .01 && b >= strip.Long - .01) { Close(); return; } over = true; string f = t.File; Close(); var c = Shelf.Add(t); c.Busy = "…";
        Movie.Run(() => { string to = Movie.Cut(f, a, b); var i = Movie.Stills(to, new[] { 0.0 }, 480); return new Item(to, Kind.video) { Home = t.Home, Seconds = b - a, Thumb = i.Count > 0 ? i[0] : t.Thumb }; }, n => { Shelf.Shut(c, false); Shelf.Add(n); }, e => { c.Busy = null; App.Sorry(T("err.trim"), e.Message); });
    }
    /// 一排縮圖和兩邊的把手
    class Strip : FrameworkElement {
        public readonly double Long; public double From, To; double at; List<System.Windows.Media.Imaging.BitmapSource> l = new List<System.Windows.Media.Imaging.BitmapSource>(); public Action<double> Moved; int grab = -1; const double Grip = 12;
        public Strip(double n) { Long = To = n; Height = 52; Cursor = System.Windows.Input.Cursors.Hand; System.Windows.Automation.AutomationProperties.SetName(this, T("trim")); } public double At { get { return at; } set { at = Math.Max(0, Math.Min(Long, value)); InvalidateVisual(); } } public List<System.Windows.Media.Imaging.BitmapSource> Pictures { set { l = value; InvalidateVisual(); } }
        double X(double t) { return Grip + (ActualWidth - Grip * 2) * t / Long; } double T_(double x) { return Math.Max(0, Math.Min(Long, (x - Grip) / Math.Max(1, ActualWidth - Grip * 2) * Long)); }
        protected override void OnRender(System.Windows.Media.DrawingContext dc) {
            double w = ActualWidth, h = Height; if (w < 60) return; dc.DrawRoundedRectangle(Look.Hot, null, new Rect(0, 0, w, h), 8, 8); double one = (w - Grip * 2) / Math.Max(1, l.Count); for (int i = 0; i < l.Count; i++) { var r = new Rect(Grip + i * one, 3, one + .5, h - 6); dc.DrawRectangle(new System.Windows.Media.ImageBrush(l[i]) { Stretch = System.Windows.Media.Stretch.UniformToFill }, null, r); }
            double a = X(From), b = X(To); var dim = Shape.Grey(Look.Dark ? 0 : 1, .6); dc.DrawRectangle(dim, null, new Rect(Grip, 3, Math.Max(0, a - Grip), h - 6)); dc.DrawRectangle(dim, null, new Rect(b, 3, Math.Max(0, w - Grip - b), h - 6)); dc.DrawRoundedRectangle(null, new System.Windows.Media.Pen(Shape.Coral, 3), new Rect(a - Grip + 1.5, 1.5, b - a + Grip * 2 - 3, h - 3), 7, 7);
            foreach (double x in new[] { a - Grip, b }) { dc.DrawRoundedRectangle(Shape.Coral, null, new Rect(x, 0, Grip, h), 4, 4); dc.DrawLine(Shape.Line(System.Windows.Media.Brushes.White, 2), new Point(x + Grip / 2, h / 2 - 7), new Point(x + Grip / 2, h / 2 + 7)); } double p = X(at); dc.DrawRoundedRectangle(System.Windows.Media.Brushes.White, new System.Windows.Media.Pen(Shape.Grey(0, .35), .6), new Rect(p - 1.5, -2, 3, h + 4), 1.5, 1.5);
            var t = new System.Windows.Media.FormattedText((To - From).ToString("0.0", System.Globalization.CultureInfo.InvariantCulture) + " s", System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new System.Windows.Media.Typeface("Segoe UI"), 11, System.Windows.Media.Brushes.White, 1); if (b - a > t.Width + 24) { var q = new Rect((a + b - t.Width) / 2 - 6, h - 23, t.Width + 12, 17); dc.DrawRoundedRectangle(Shape.Grey(0, .55), null, q, 8, 8); dc.DrawText(t, new Point(q.X + 6, q.Y + 1)); }
        }
        protected override void OnMouseLeftButtonDown(System.Windows.Input.MouseButtonEventArgs e) { double x = e.GetPosition(this).X; double a = X(From), b = X(To); grab = x < a + 6 && x > a - Grip - 6 ? 0 : x > b - 6 && x < b + Grip + 6 ? 1 : 2; if (grab == 0 && x > b - 6 && Math.Abs(x - b) < Math.Abs(x - a)) grab = 1; CaptureMouse(); Drag(x); }
        void Drag(double x) { double least = Math.Min(.2, Long); if (grab == 0) { From = Math.Min(T_(x + Grip / 2), To - least); From = Math.Max(0, From); Moved(From); } else if (grab == 1) { To = Math.Max(T_(x - Grip / 2), From + least); To = Math.Min(Long, To); Moved(Math.Max(From, To - .04)); } else if (grab == 2) Moved(Math.Max(From, Math.Min(To, T_(x)))); InvalidateVisual(); }
        protected override void OnMouseMove(System.Windows.Input.MouseEventArgs e) { if (IsMouseCaptured) Drag(e.GetPosition(this).X); } protected override void OnMouseLeftButtonUp(System.Windows.Input.MouseButtonEventArgs e) { grab = -1; ReleaseMouseCapture(); }
    }
}
