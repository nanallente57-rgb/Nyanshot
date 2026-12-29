using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using Forms = System.Windows.Forms;

/// 需要直接問 Windows 的事。座標一律是螢幕上真正的像素
static class Native {
    public struct P { public int X, Y; } public struct R { public int L, T, Rt, B; public Rect Rect { get { return new Rect(L, T, Math.Max(0, Rt - L), Math.Max(0, B - T)); } } }
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i); [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint key); [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h); [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out P p); [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int t, uint f); [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
    [DllImport("user32.dll")] static extern bool SetWindowDisplayAffinity(IntPtr h, uint a); [DllImport("user32.dll")] static extern short GetAsyncKeyState(int k); [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int n); [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out R v, int n); [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int n);
    [DllImport("dwmapi.dll")] static extern int DwmExtendFrameIntoClientArea(IntPtr h, ref M m); struct M { public int L, R, T, B; }
    [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(P p, uint f); [DllImport("shcore.dll")] static extern int GetDpiForMonitor(IntPtr m, int kind, out uint x, out uint y);

    public static IntPtr Handle(Window w) { return new WindowInteropHelper(w).EnsureHandle(); }
    public static int Build { get { return Environment.OSVersion.Version.Build; } }
    /// 請系統在視窗後面鋪毛玻璃，加上圓角和影子（Windows 11 22H2 起才有）。不行就回 false
    public static bool Glass(Window w, bool dark) {
        try {
            if (Build < 22621) return false; var h = Handle(w); int d = dark ? 1 : 0, round = 2, acrylic = 3; var m = new M { L = -1, R = -1, T = -1, B = -1 };
            DwmSetWindowAttribute(h, 20, ref d, 4); DwmSetWindowAttribute(h, 33, ref round, 4); if (DwmExtendFrameIntoClientArea(h, ref m) != 0 || DwmSetWindowAttribute(h, 38, ref acrylic, 4) != 0) return false;
            HwndSource.FromHwnd(h).CompositionTarget.BackgroundColor = Colors.Transparent; return true;
        } catch { return false; }
    }
    /// 標題列跟著深色
    public static void DarkTitle(Window w, bool dark) { int d = dark ? 1 : 0; try { DwmSetWindowAttribute(Handle(w), 20, ref d, 4); } catch { } }
    /// 先藏起來畫好，再一次露出來，才不會閃一下白
    public static void Cloak(Window w, bool on) { int v = on ? 1 : 0; try { DwmSetWindowAttribute(Handle(w), 13, ref v, 4); } catch { } }
    /// 不出現在 Alt+Tab；still＝點了也不搶鍵盤；through＝滑鼠穿過去
    public static void Style(Window w, bool still, bool through) { var h = Handle(w); SetWindowLong(h, -20, GetWindowLong(h, -20) | 0x80 | (still ? 0x08000000 : 0) | (through ? 0x20 : 0)); }
    /// 截圖和錄影都拍不到這個視窗（Windows 10 2004 起）
    public static bool Unseen(Window w) { return Unseen(Handle(w)); } public static bool Unseen(IntPtr h) {
        #if SELFTEST
        if (Environment.GetEnvironmentVariable("NYANSHOT_SEEN") != null) return true;   // 測試時要拍得到自己
        #endif
        return SetWindowDisplayAffinity(h, 0x11);
    }
    public static Point Cursor() { P p; GetCursorPos(out p); return new Point(p.X, p.Y); }
    public static Rect Box(IntPtr h) { R r; GetWindowRect(h, out r); return r.Rect; }
    public static Rect Box(Window w) { return Box(Handle(w)); }
    /// 看得到的那一塊，不含 Windows 藏在外面的邊
    public static Rect Seen(IntPtr h) { R r; return DwmGetWindowAttribute(h, 9, out r, 16) == 0 && r.Rt > r.L ? r.Rect : Box(h); }
    static bool Cloaked(IntPtr h) { int v; return DwmGetWindowAttribute(h, 14, out v, 4) == 0 && v != 0; }
    public static void Place(Window w, Rect r) { SetWindowPos(Handle(w), IntPtr.Zero, (int)Math.Round(r.X), (int)Math.Round(r.Y), (int)Math.Round(r.Width), (int)Math.Round(r.Height), 0x14); }
    public static void Move(Window w, double x, double y) { SetWindowPos(Handle(w), IntPtr.Zero, (int)Math.Round(x), (int)Math.Round(y), 0, 0, 0x15); }
    /// 疊到最上面，不搶鍵盤
    public static void Raise(Window w) { SetWindowPos(Handle(w), new IntPtr(-1), 0, 0, 0, 0, 0x13); }
    public static bool Down(int key) { return GetAsyncKeyState(key) < 0; } public static bool Shift { get { return Down(0x10); } }
    /// 按著 Alt 用滑鼠時，插一個沒有作用的鍵，放開 Alt 才不會打開別人或自己的選單
    public static bool Alt { get { if (!Down(0x12)) return false; int t = Environment.TickCount; if (t - hid > 100 || t < hid) { hid = t; keybd_event(0xE8, 0, 0, IntPtr.Zero); keybd_event(0xE8, 0, 2, IntPtr.Zero); } return true; } } static int hid; [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, IntPtr e);
    /// 沒有標題列的視窗，單按 Alt 不要進入看不見的系統選單
    public static void NoMenu(Window w) { HwndSource.FromHwnd(Handle(w)).AddHook(still); } static readonly HwndSourceHook still = Still; static IntPtr Still(IntPtr h, int m, IntPtr a, IntPtr b, ref bool done) { if (m == 0x112 && ((int)a.ToInt64() & 0xFFF0) == 0xF100) done = true; return IntPtr.Zero; }
    /// 滑鼠主鍵有沒有按著（左右手互換也算對）
    public static bool Pressed { get { return Down(GetSystemMetrics(23) != 0 ? 2 : 1); } }
    public static double Dpi(Point p) { try { uint x, y; if (GetDpiForMonitor(MonitorFromPoint(new P { X = (int)p.X, Y = (int)p.Y }, 2), 0, out x, out y) == 0 && x > 0) return x / 96.0; } catch { } return 1; }
    static int Theme(string k) { try { return (int)Microsoft.Win32.Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", k, 1); } catch { return 1; } }
    public static bool DarkMode { get { return Theme("AppsUseLightTheme") == 0; } } public static bool DarkBar { get { return Theme("SystemUsesLightTheme") == 0; } }

    // 滑鼠底下是哪個視窗
    delegate bool Each(IntPtr h, IntPtr p); [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr p); [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h); [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n); [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    public class Win { public IntPtr H; public Rect Box; public string Name; }
    public static readonly HashSet<IntPtr> Ghosts = new HashSet<IntPtr>();
    /// 由前到後
    public static List<Win> Windows() {
        var l = new List<Win>(); var s = new StringBuilder(256);
        EnumWindows((h, _) => {
            if (!IsWindowVisible(h) || IsIconic(h) || Ghosts.Contains(h) || Cloaked(h) || (GetWindowLong(h, -20) & 0x20) != 0) return true; var r = Seen(h); if (r.Width <= 40 || r.Height <= 40) return true;
            s.Length = 0; GetClassName(h, s, 256); string c = s.ToString(); if (c == "Progman" || c == "WorkerW") return true; s.Length = 0; GetWindowText(h, s, 256); l.Add(new Win { H = h, Box = r, Name = s.ToString() }); return true;
        }, IntPtr.Zero); return l;
    }
    /// 有標題列或可以拉邊的一般視窗
    static bool Framed(IntPtr h) { return !IsZoomed(h) && (GetWindowLong(h, -16) & 0x00C40000) != 0; }
    /// Windows 11 會切成圓角
    public static bool Rounded(IntPtr h) { return Build >= 22000 && Framed(h); }
    /// 最外圈的邊線是半透明的，會透出後面的東西，截視窗時不要
    public static Rect Inner(IntPtr h, Rect r) { if (!Framed(h)) return r; int n; if (DwmGetWindowAttribute(h, 37, out n, 4) != 0 || n < 1) n = 1; return r.Width > n * 2 + 8 && r.Height > n * 2 + 8 ? new Rect(r.X + n, r.Y + n, r.Width - n * 2, r.Height - n * 2) : r; }

    [StructLayout(LayoutKind.Sequential)] struct MouseIn { public int X, Y, Data, Flags, Time; public IntPtr Extra; } [StructLayout(LayoutKind.Sequential)] struct In { public int Type; public MouseIn M; } [DllImport("user32.dll")] static extern uint SendInput(uint n, In[] i, int size);
    /// 滾輪往下 n（120 是一格）
    public static bool Wheel(int n) { return SendInput(1, new[] { new In { M = new MouseIn { Data = -n, Flags = 0x800 } } }, Marshal.SizeOf(typeof(In))) == 1; }
}

/// 一個螢幕
class Mon {
    public Rect Area, Work; public double K; public string Id;
    static Rect To(System.Drawing.Rectangle r) { return new Rect(r.X, r.Y, r.Width, r.Height); }
    Mon(Forms.Screen s) { Area = To(s.Bounds); Work = To(s.WorkingArea); Id = s.DeviceName; K = Native.Dpi(new Point(Area.X + Area.Width / 2, Area.Y + Area.Height / 2)); }
    public static List<Mon> All { get { return Forms.Screen.AllScreens.Select(s => new Mon(s)).ToList(); } }
    public static Mon At(Point p) { return new Mon(Forms.Screen.FromPoint(new System.Drawing.Point((int)p.X, (int)p.Y))); }
    public static Mon Mouse { get { return At(Native.Cursor()); } }
    public bool Same(Mon o) { return Id == o.Id && Area == o.Area && K == o.K; }
}
