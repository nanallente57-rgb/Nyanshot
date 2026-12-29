using System;
using static Words;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Runtime.Versioning;
using System.Threading;
using System.Windows;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Forms = System.Windows.Forms;

[assembly: AssemblyTitle("Nyanshot")] [assembly: AssemblyProduct("Nyanshot")] [assembly: AssemblyDescription("Screenshots and recordings")] [assembly: AssemblyVersion("1.7.0.0")] [assembly: AssemblyFileVersion("1.7.0.0")] [assembly: TargetFramework(".NETFramework,Version=v4.8", FrameworkDisplayName = ".NET Framework 4.8")]

/// 從這裡開始。這裡不直接碰視窗的東西，所以不管是電腦上少了什麼，還是我們自己出錯，都說得出原因，不會悄悄不見
static class Entry {
    public const string Version = "1.7";
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int MessageBoxW(IntPtr h, string s, string title, uint kind);
    [STAThread] static int Main(string[] a) {
        try {
            #if SELFTEST
            if (a.Length > 0) return SelfTest.Run(a);
            #endif
            Go(); return 0;
        } catch (Exception e) { Say(e); return 1; }
    }
    [MethodImpl(MethodImplOptions.NoInlining)] static void Go() { App.Begin(); }
    public static void Say(Exception e) {
        string a = "Nyanshot ran into a problem and has to close.", b = "To report it, press Ctrl+C to copy this message."; try { a = T("broke"); b = T("brokeSay"); } catch { }
        string s = e.ToString(), me = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile); if (me != "") s = s.Replace(me, "%USERPROFILE%"); if (s.Length > 1500) s = s.Substring(0, 1500) + "…";
        MessageBoxW(IntPtr.Zero, a + "\n\n" + b + "\n\n" + s + "\n\nNyanshot " + Version + ", Windows " + Environment.OSVersion.Version + ", .NET " + Environment.Version, "Nyanshot", 0x10);
    }
}

/// 每一種截法。名字會存進設定，別改；順序就是選單的順序
enum Act { all, area, last, screen, window, scroll, timer, record, reopen, clip }

class App : Application {
    static Forms.NotifyIcon tray; static Flyout menu; static DateTime shut; public static readonly Keys Keys = new Keys(); static bool broken;
    public static void Begin() {
        string own = Prefs.Settings.ToLowerInvariant().GetHashCode() + ""; bool first;
        using (new Mutex(true, "Nyanshot.One" + own, out first)) using (var knock = new EventWaitHandle(false, EventResetMode.AutoReset, "Nyanshot.Knock" + own)) {
            if (!first) { knock.Set(); return; }   // 已經開著：叫它打開設定，自己結束
            var a = new App { ShutdownMode = ShutdownMode.OnExplicitShutdown }; a.Startup += delegate { Start(); ThreadPool.RegisterWaitForSingleObject(knock, delegate { a.Dispatcher.BeginInvoke(new Action(() => Settings.Open())); }, null, -1, false); };
            a.Exit += delegate { if (tray != null) tray.Dispose(); Keys.Off(); }; a.DispatcherUnhandledException += (s, e) => { e.Handled = true; if (broken) return; broken = true; if (tray != null) tray.Visible = false; Entry.Say(e.Exception); a.Shutdown(1); }; a.Run();
        }
    }
    public static void Later(double seconds, Action f) { var t = new DispatcherTimer { Interval = TimeSpan.FromSeconds(seconds) }; t.Tick += delegate { t.Stop(); f(); }; t.Start(); }
    public static void Quit() {
        if (Recorder.Running) { Recorder.Stop(Quit); return; }   // 錄到一半：先收好檔案再結束
        Current.Shutdown();
    }
    static void Start() {
        Look.Refresh(); Prefs.Load(); Words.Refresh(); Item.Tidy(); tray = new Forms.NotifyIcon { Text = "Nyanshot", Visible = true }; Face();
        tray.MouseUp += (s, e) => { if (Recorder.Running && e.Button == Forms.MouseButtons.Left) Recorder.Stop(); else if (e.Button == Forms.MouseButtons.Left || e.Button == Forms.MouseButtons.Right) Menu(); };
        Keys.Fire = Take; Keys.Reload(); Recorder.Changed += Face;
        Microsoft.Win32.SystemEvents.DisplaySettingsChanged += delegate { Current.Dispatcher.BeginInvoke(new Action(() => { Picker.Cancel(); Shelf.Arrange(null); })); };
        Microsoft.Win32.SystemEvents.UserPreferenceChanged += delegate { Current.Dispatcher.BeginInvoke(new Action(() => { Look.Refresh(); Face(); })); };
        if (Prefs.First) Pin.Say(T("hello") + "\n" + T("helloSay", Keys.Label(Act.area)) + "\n\n" + T("helloShut"));   // 系統通知常常是關著的，所以自己貼一張
    }
    /// 工作列的貓。錄影時整隻變紅，滑過去看得到錄了多久
    static System.Drawing.Icon now; static string look;
    public static void Face() {
        if (tray == null) return; string s = Recorder.Running + "," + Recorder.Paused + "," + Prefs.Text("color") + "," + Native.DarkBar; tray.Text = Recorder.Running ? "Nyanshot " + Recorder.Clock : "Nyanshot"; if (s == look) return; look = s;
        var old = now; tray.Icon = now = Sticker.Icon(Recorder.Running, Recorder.Paused); if (old != null) old.Dispose();
    }

    static void Menu() {
        if (menu != null || (DateTime.UtcNow - shut).TotalMilliseconds < 250) return; menu = TrayMenu(); menu.Closed += delegate { menu = null; shut = DateTime.UtcNow; }; menu.Open(Native.Cursor(), true);
    }
    public static string Name(Act a) { return T("act." + a); }
    static string Icon(Act a) { return a == Act.reopen ? "back" : a == Act.clip ? "note" : a.ToString(); }
    public static Flyout TrayMenu() {
        var f = new Flyout(268); Action<Act, bool> add = (a, on) => f.Item(Name(a), Keys.Label(a), () => Pick(a), on, null, Icon(a));
        foreach (Act a in Enum.GetValues(typeof(Act))) if (a != Act.reopen && a != Act.clip) add(a, a != Act.last || Prefs.Text("lastScreen") != ""); f.Line();
        f.Item(T("menu.open"), "", OpenFile, true, null, "edit").Item(T("menu.openClip"), "", OpenPaste, Clip.HasImage, null, "paste"); add(Act.clip, true); f.Item(T("menu.pinFile"), "", PinFile, true, null, "pin").Line(); add(Act.reopen, Shelf.Closed.Count > 0);
        return f.Line().Item(T("menu.settings"), "", () => Settings.Open(), true, null, "gear").Item(T("menu.quit"), "", Quit, true, null, "close");
    }
    /// 等選單整個消失再拍，免得拍到殘影
    static void Pick(Act a) { Later(.12, () => Take(a)); }
    static Item Choose(string title) {
        var d = new Microsoft.Win32.OpenFileDialog { Title = title, Filter = "PNG, JPEG, GIF, BMP, TIFF, WebP, HEIC|*.png;*.jpg;*.jpeg;*.gif;*.bmp;*.tif;*.tiff;*.webp;*.heic;*.ico" }; if (d.ShowDialog() != true) return null;
        var i = Pic.Read(d.FileName); if (i == null) { Sorry(T("err.noImage"), Path.GetFileName(d.FileName)); return null; } return new Item(i, Mon.Mouse.K);
    }
    static void OpenFile() { var t = Choose(T("open")); if (t != null) Editor.Open(t); }
    static void PinFile() { var t = Choose(T("pinIt")); if (t != null) Pin.Show_(t.Image, t.K, Mon.Mouse, t.Cat); }
    static void OpenPaste() { var i = Clip.Image(); if (i == null) Sorry(T("err.noImage"), T("err.noImageSay")); else Editor.Open(new Item(i, Mon.Mouse.K)); }

    // 截

    public static void Take(Act a) {
        if (a == Act.reopen) { Shelf.Reopen(); return; }
        if (a == Act.clip) { if (!Pin.Paste()) Sorry(T("err.noClip"), T("err.noClipSay")); return; }
        if (Recorder.Running && a == Act.record) { Recorder.Stop(); return; } if (Timing.Running) { Timing.Stop(); Picker.Release(); return; } if (Scroller.Running) { if (a == Act.scroll) Scroller.Done(); return; }
        if (Recorder.Running && (a == Act.all || a == Act.scroll || a == Act.timer)) return;   // 錄影時框還在用
        if (a == Act.screen) { var m = Mon.Mouse; Shoot(m.Area, m); } else if (a == Act.last) { var m = Mon.All.FirstOrDefault(x => x.Id == Prefs.Text("lastScreen")) ?? Mon.Mouse; var r = Prefs.Last(m); if (r != null) Shoot(Rect.Offset(r.Value, m.Area.X, m.Area.Y), m); } else Picker.Begin(a);
    }
    /// 直接拍現在的畫面。r 是螢幕上的像素
    public static void Shoot(Rect r, Mon m) { try { var i = Shot.Area(r, Prefs.On("cursor")); Shot.Click(); Give(i, m); } catch (Exception e) when (!(e is NullReferenceException)) { Sorry(T("err.shot"), e.Message); } }
    public static void Give(BitmapSource i, Mon m) { Deliver(new Item(i, m.K) { Home = m }); }
    /// 截完之後做什麼，照設定
    public static void Deliver(Item t) {
        bool rec = t.Kind != Kind.image; string k = rec ? ".rec" : ""; if (Prefs.On("copy" + k)) t.Copy(); if (Prefs.On("save" + k)) t.Save(); if (!rec && Prefs.On("pin")) Pin.Show_(t.Image, t.K, t.Home, t.Cat);
        if (!rec && Prefs.On("edit")) Editor.Open(t); else if (t.Kind == Kind.video && Prefs.On("trim")) Trimmer.Open(t); else if (Prefs.On("card" + k)) Shelf.Add(t);
    }
    /// 設定裡換了語言：開著的都跟著換
    public static void Speak() { Words.Refresh(); foreach (var c in Shelf.Cards) c.Speak(); foreach (var e in Editor.All.ToList()) e.Speak(); }
    public static void Sorry(string a, string b) { MessageBox.Show(a + "\n\n" + b, "Nyanshot", MessageBoxButton.OK, MessageBoxImage.None); }
}

/// 全域快速鍵
class Keys {
    public Action<Act> Fire = a => { }; HwndSource w; readonly HashSet<Act> taken = new HashSet<Act>(); static readonly Act[] all = (Act[])Enum.GetValues(typeof(Act)); Action esc;
    /// 存成「修飾鍵,按鍵」；空字串＝不用
    static bool Parse(Act n, out ModifierKeys m, out Key k) { var p = Prefs.Text("key." + n).Split(','); int a = 0, b = 0; bool ok = p.Length == 2 && int.TryParse(p[0], out a) && int.TryParse(p[1], out b); m = (ModifierKeys)a; k = (Key)b; return ok; }
    public static string Label(Act n) { ModifierKeys m; Key k; return Parse(n, out m, out k) ? Text(m, k) : ""; }
    static string Text(ModifierKeys m, Key k) {
        string s = "", t = k.ToString(); if ((m & ModifierKeys.Control) != 0) s += "Ctrl+"; if ((m & ModifierKeys.Alt) != 0) s += "Alt+"; if ((m & ModifierKeys.Shift) != 0) s += "Shift+"; if ((m & ModifierKeys.Windows) != 0) s += "Win+";
        return s + (k == Key.Snapshot ? "PrtSc" : k == Key.Space ? T("key.space") : k == Key.Next ? "PgDn" : k == Key.Prior ? "PgUp" : t.Length == 2 && t[0] == 'D' && char.IsDigit(t[1]) ? t.Substring(1) : t);
    }
    public void Set(Act n, ModifierKeys m, Key k) { if (k != Key.None) foreach (Act o in all) { ModifierKeys a; Key b; if (o != n && Parse(o, out a, out b) && a == m && b == k) Prefs.Set("key." + o, ""); } Prefs.Set("key." + n, k == Key.None ? "" : (int)m + "," + (int)k); Reload(); }
    public bool Taken(Act n) { return taken.Contains(n); }
    public void Off() { if (w != null) for (int i = 0; i < all.Length; i++) Native.UnregisterHotKey(w.Handle, i + 1); }
    public void Reload() {
        if (w == null) { w = new HwndSource(new HwndSourceParameters("Nyanshot keys") { ParentWindow = new IntPtr(-3), WindowStyle = 0, Width = 0, Height = 0 }); w.AddHook(delegate (IntPtr h, int msg, IntPtr a, IntPtr b, ref bool done) { if (msg == 0x312) { done = true; int i = a.ToInt32() - 1; if (i == 98) { if (esc != null) esc(); } else if (i >= 0 && i < all.Length) Fire(all[i]); } return IntPtr.Zero; }); }
        Off(); taken.Clear(); for (int i = 0; i < all.Length; i++) { ModifierKeys m; Key k; if (Parse(all[i], out m, out k) && !Native.RegisterHotKey(w.Handle, i + 1, (uint)m | 0x4000, (uint)KeyInterop.VirtualKeyFromKey(k))) taken.Add(all[i]); }
    }
    /// 倒數、自動捲的時候鍵盤在別的程式手上，Esc 要登記了才收得到；用完就還回去
    public void Esc(Action f) { if (w == null) return; if (esc != null) Native.UnregisterHotKey(w.Handle, 99); esc = f; if (f != null) Native.RegisterHotKey(w.Handle, 99, 0, 0x1B); }
    /// 按到的是哪個組合：至少要有 Ctrl、Alt 或 Win，功能鍵和 PrtSc 可以單獨用
    public static bool Good(KeyEventArgs e, out ModifierKeys m, out Key k) {
        k = e.Key == Key.System ? e.SystemKey : e.Key == Key.ImeProcessed ? e.ImeProcessedKey : e.Key; m = Keyboard.Modifiers; if (Native.Down(0x5B) || Native.Down(0x5C)) m |= ModifierKeys.Windows;
        if (new[] { Key.None, Key.LeftCtrl, Key.RightCtrl, Key.LeftAlt, Key.RightAlt, Key.LeftShift, Key.RightShift, Key.LWin, Key.RWin }.Contains(k)) return false; return (m & (ModifierKeys.Control | ModifierKeys.Alt | ModifierKeys.Windows)) != 0 || k >= Key.F1 && k <= Key.F24 || k == Key.Snapshot;
    }
}
