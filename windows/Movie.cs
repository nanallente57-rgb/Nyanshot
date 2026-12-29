using System;
using static Words;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

/// Windows 內建的影音元件（Media Foundation）。只列出用得到的，其他的位置用 _ 佔著
static class MF {
    [ComImport, Guid("2cd2d921-c447-44a7-a13c-4adabfc247e3"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] public interface Attributes {
        void _0(); void _1(); void _2(); void _3(); void GetUINT32(ref Guid k, out int v); void GetUINT64(ref Guid k, out long v); void _6(); void GetGUID(ref Guid k, out Guid v); void _8(); void _9(); void _10(); void _11(); void GetBlob(ref Guid k, [Out, MarshalAs(UnmanagedType.LPArray, SizeParamIndex = 2)] byte[] b, int n, IntPtr got); void _13(); void _14(); void _15(); void _16(); void _17(); void SetUINT32(ref Guid k, int v); void SetUINT64(ref Guid k, long v); void _20(); void SetGUID(ref Guid k, ref Guid v);
    }
    [ComImport, Guid("44ae0fa8-ea31-4109-8d2e-4cae4997c555"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] public interface MediaType { }
    [ComImport, Guid("c40a00f2-b93a-4d80-ae8c-5a1c634f58e4"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] public interface Sample {
        void _0(); void _1(); void _2(); void _3(); void _4(); void _5(); void _6(); void _7(); void _8(); void _9(); void _10(); void _11(); void _12(); void _13(); void _14(); void _15(); void _16(); void _17(); void _18(); void _19(); void _20(); void _21(); void _22(); void _23(); void _24(); void _25(); void _26(); void _27(); void _28(); void _29();
        void _30(); void _31(); void GetTime(out long t); void SetTime(long t); void GetDuration(out long t); void SetDuration(long t); void _36(); void _37(); void Contiguous(out Buffer b); void AddBuffer(Buffer b);
    }
    [ComImport, Guid("045FA593-8799-42b8-BC8D-8968C6453507"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] public interface Buffer { void Lock(out IntPtr p, out int most, out int now); void Unlock(); void GetLength(out int n); void SetLength(int n); }
    [ComImport, Guid("3137f1cd-fe5e-4805-a5d8-fb477448cb3d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] public interface SinkWriter { void AddStream(MediaType t, out int i); void SetInput(int i, MediaType t, Attributes a); void Begin(); void Write(int i, Sample s); void _4(); void _5(); void EndOfSegment(int i); void _7(); void Finish(); }
    [ComImport, Guid("70ae66f2-c809-4e4f-8915-bdcb406b7993"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] public interface SourceReader { void _0(); void Select(int i, [MarshalAs(UnmanagedType.Bool)] bool y); [PreserveSig] int GetNative(int i, int n, out MediaType t); void GetCurrent(int i, out MediaType t); void SetCurrent(int i, IntPtr z, MediaType t); void Seek(ref Guid f, ref Prop p); void Read(int i, int flags, out int stream, out int state, out long time, out Sample s); void _7(); void _8(); void GetAttribute(int i, ref Guid k, out Prop p); }
    [StructLayout(LayoutKind.Explicit, Size = 24)] public struct Prop { [FieldOffset(0)] public ushort Kind; [FieldOffset(8)] public long Value; }
    [DllImport("mfplat.dll", PreserveSig = false)] static extern void MFStartup(int v, int f); [DllImport("mfplat.dll", PreserveSig = false)] static extern void MFCreateMediaType(out MediaType t); [DllImport("mfplat.dll", PreserveSig = false)] static extern void MFCreateSample(out Sample s); [DllImport("mfplat.dll", PreserveSig = false)] static extern void MFCreateMemoryBuffer(int n, out Buffer b); [DllImport("mfplat.dll", PreserveSig = false)] static extern void MFCreateAttributes(out Attributes a, int n);
    [DllImport("mfreadwrite.dll", CharSet = CharSet.Unicode, PreserveSig = false)] static extern void MFCreateSinkWriterFromURL(string u, IntPtr s, Attributes a, out SinkWriter w); [DllImport("mfreadwrite.dll", CharSet = CharSet.Unicode, PreserveSig = false)] static extern void MFCreateSourceReaderFromURL(string u, Attributes a, out SourceReader r);

    static Guid G(string s) { return new Guid(s); } static Guid F(uint cc) { return new Guid(cc, 0, 0x10, 0x80, 0, 0, 0xAA, 0, 0x38, 0x9B, 0x71); }
    static readonly Guid major = G("48eba18e-f8c9-4687-bf11-0a74c9f96a8f"), sub = G("f7e34c9a-42e8-4714-b74b-cb29d72c35e5"), rate = G("20332624-fb0d-4d9e-bd0d-cbf6786c102e"), scan = G("e2724bb8-e676-4806-b4b2-a8d6efb44ccd"), size = G("1652c33d-d6b2-4012-b834-72030849a37d"), fps = G("c459a2e8-3d2c-4e44-b132-fee5156c7bb0"), aspect = G("c6376a1e-8d0a-4027-be45-6d9a0ad39bb6"), profile = G("ad76a80b-2d5c-4e0b-b375-64e520137036"), keys = G("c16eb52b-73a1-476f-8d62-839d6a020652"), stride = G("644b4e48-1e02-4516-b0eb-c01ca9d49ac6"), window = G("d7388766-18fe-48c6-a177-ee894867c8c4"),
        matrix = G("3e23d450-2c75-4d25-a00e-b91670d12327"), primaries = G("dbfbe4d7-0740-4ee0-8192-850ab0e21935"), curve = G("5fb0fce9-be5c-4935-a811-ec838f8eed93"), range = G("c21b8ee5-b956-4071-8daf-325edf5cab11"), channels = G("37e48bf5-645e-4c5b-89de-ada9e29b696a"), hertz = G("5faeeae7-0290-4c31-9e8a-c534f68d9dba"), block = G("322de230-9eeb-43bd-ab7a-ff412251541d"), bytes = G("1aab75c8-cfef-451c-ab95-ac034b8e1731"), bits = G("f2deb57f-40fa-4764-aa33-ed4f2d1ff669"),
        video = F(0x73646976), audio = F(0x73647561), h264 = F(0x34363248), nv12 = F(0x3231564E), pcm = F(1), aac = F(0x1610), hardware = G("a634a91c-822b-41b9-a494-4de4643612b0"), length = G("6c990d33-bb8e-477a-8598-0d5d96fcd88a");
    static void Set(object o, Guid k, int v) { ((Attributes)o).SetUINT32(ref k, v); } static void Set(object o, Guid k, int a, int b) { ((Attributes)o).SetUINT64(ref k, (long)a << 32 | (uint)b); } static void Set(object o, Guid k, Guid v) { ((Attributes)o).SetGUID(ref k, ref v); } static int Get(object o, Guid k, int none) { int v; try { ((Attributes)o).GetUINT32(ref k, out v); return v; } catch (COMException) { return none; } }
    static bool on; static void Start() { if (on) return; try { MFStartup(0x20070, 0); on = true; } catch (Exception e) when (e is DllNotFoundException || e is EntryPointNotFoundException) { throw new InvalidOperationException(T("err.media")); } }
    static MediaType Kind(Guid a, Guid b) { MediaType t; MFCreateMediaType(out t); Set(t, major, a); Set(t, sub, b); return t; }
    static MediaType Picture(Guid b, int w, int h, int f) { var t = Kind(video, b); Set(t, size, w, h); Set(t, fps, f, 1); Set(t, aspect, 1, 1); Set(t, scan, 2); Set(t, matrix, 1); Set(t, primaries, 2); Set(t, curve, 5); Set(t, range, 2); return t; }
    static MediaType Sound(Guid b) { var t = Kind(audio, b); Set(t, channels, 2); Set(t, hertz, 48000); Set(t, bits, 16); if (b == aac) Set(t, bytes, 20000); else { Set(t, block, 4); Set(t, bytes, 192000); } return t; }
    static Sample Wrap(byte[] d, int n, long at, long len) { Buffer b; MFCreateMemoryBuffer(n, out b); IntPtr p; int x, y; b.Lock(out p, out x, out y); Marshal.Copy(d, 0, p, n); b.Unlock(); b.SetLength(n); Sample s; MFCreateSample(out s); s.AddBuffer(b); s.SetTime(at); s.SetDuration(len); Marshal.ReleaseComObject(b); return s; }

    /// 寫成 mp4：H.264 畫面，有聲音就多一軌 AAC。時間單位是千萬分之一秒
    public sealed class Tape : IDisposable {
        SinkWriter w; readonly int v, a = -1; public readonly int W, H; readonly string path; bool ended;
        public Tape(string to, int width, int height, int f, bool sound) {
            Start(); W = width; H = height; path = to; int flow = (int)Math.Min(40000000, Math.Max(2000000, (double)W * H * Math.Sqrt(f) * .65));
            for (int hw = 1; ; hw--) try {   // 先用顯示卡的編碼器，不行才用 Windows 自己的
                Attributes o; MFCreateAttributes(out o, 1); Set(o, hardware, hw); MFCreateSinkWriterFromURL(to, IntPtr.Zero, o, out w); var t = Picture(h264, W, H, f); Set(t, rate, flow); Set(t, profile, 100); Set(t, keys, f * 2); w.AddStream(t, out v); w.SetInput(v, Picture(nv12, W, H, f), null); if (sound) { w.AddStream(Sound(aac), out a); w.SetInput(a, Sound(pcm), null); } w.Begin(); break;
            } catch (Exception e) when (e is COMException || e is InvalidCastException || e is ArgumentException) { Drop(); if (hw == 0) throw new InvalidOperationException(T("err.media") + " (0x" + e.HResult.ToString("X8") + ")"); }
        }
        public void Frame(byte[] d, long at, long len) { var s = Wrap(d, W * H * 3 / 2, at, len); w.Write(v, s); Marshal.ReleaseComObject(s); }
        public void Sound(byte[] d, int n, long at) { if (a < 0) return; var s = MF.Wrap(d, n, at, n / 4 * 10000000L / 48000); w.Write(a, s); Marshal.ReleaseComObject(s); }
        static MediaType Sound(Guid g) { return MF.Sound(g); }
        public void End() { ended = true; w.Finish(); Drop(); }
        void Drop() { if (w != null) { Marshal.FinalReleaseComObject(w); w = null; } }
        public void Dispose() { Drop(); if (!ended) try { File.Delete(path); } catch (IOException) { } catch (UnauthorizedAccessException) { } }
    }

    /// 讀影片，一次只讀一種：畫面給 NV12，聲音給 48k 雙聲道 16 位元
    public sealed class Reel : IDisposable {
        SourceReader r; public int W, H; int row, high, left, top; public bool Sound; public readonly long Length; public const int Video = unchecked((int)0xFFFFFFFC), Audio = unchecked((int)0xFFFFFFFD), All = unchecked((int)0xFFFFFFFE), Media = unchecked((int)0xFFFFFFFF);
        public Reel(string f, bool sound) {
            Start(); Attributes o; MFCreateAttributes(out o, 1); Set(o, hardware, 0); MFCreateSourceReaderFromURL(f, o, out r); r.Select(All, false); MediaType t; if (!sound) { r.Select(Video, true); r.SetCurrent(Video, IntPtr.Zero, Kind(video, nv12)); Shape_(); } else if (r.GetNative(Audio, 0, out t) == 0) { r.Select(Audio, true); r.SetCurrent(Audio, IntPtr.Zero, MF.Sound(pcm)); Sound = true; } Prop p; var k = length; r.GetAttribute(Media, ref k, out p); Length = p.Value;
        }
        void Shape_() { MediaType t; r.GetCurrent(Video, out t); long z; var k = size; ((Attributes)t).GetUINT64(ref k, out z); W = (int)(z >> 32); high = H = (int)z; row = Get(t, stride, W); if (row <= 0) row = W; try { var b = new byte[16]; k = window; ((Attributes)t).GetBlob(ref k, b, 16, IntPtr.Zero); left = BitConverter.ToInt16(b, 2); top = BitConverter.ToInt16(b, 6); W = BitConverter.ToInt32(b, 8); H = BitConverter.ToInt32(b, 12); } catch (COMException) { } W &= ~1; H &= ~1; }
        public void Seek(long t) { var g = Guid.Empty; var p = new Prop { Kind = 20, Value = t }; r.Seek(ref g, ref p); }
        /// 下一塊；沒有了回 null。which：畫面是 0、聲音是 1
        public byte[] Next(int stream, out long at) {
            while (true) {
                int i, state; Sample s; r.Read(stream, 0, out i, out state, out at, out s); if ((state & 0x20) != 0 && stream == Video) Shape_(); if (s == null) { if ((state & 2) != 0) return null; continue; } Buffer b; s.Contiguous(out b); IntPtr p; int most, n; b.Lock(out p, out most, out n); byte[] d;
                if (stream == Audio) { d = new byte[n]; Marshal.Copy(p, d, 0, n); } else { d = new byte[W * H * 3 / 2]; for (int y = 0; y < H; y++) Marshal.Copy(p + (y + top) * row + left, d, y * W, W); for (int y = 0; y < H / 2; y++) Marshal.Copy(p + high * row + (y + top / 2) * row + left / 2 * 2, d, W * H + y * W, W); } b.Unlock(); Marshal.ReleaseComObject(b); Marshal.ReleaseComObject(s); return d;
            }
        }
        public void Dispose() { if (r != null) { Marshal.FinalReleaseComObject(r); r = null; } }
    }

    /// BGRA → NV12（BT.709，影片範圍）
    public static unsafe void ToNV12(IntPtr src, int w, int h, byte[] to) {
        Parallel.For(0, h / 2, j => {
            fixed (byte* d = to) for (int k = 0; k < 2; k++) { byte* s = (byte*)src + (long)(j * 2 + k) * w * 4, y = d + (j * 2 + k) * w; for (int x = 0; x < w; x++, s += 4) y[x] = (byte)(((4064 * s[0] + 40254 * s[1] + 11966 * s[2] + 32768) >> 16) + 16); }
            fixed (byte* d = to) { byte* a = (byte*)src + (long)(j * 2) * w * 4, b = a + w * 4, c = d + w * h + j * w; for (int x = 0; x < w; x += 2, a += 8, b += 8) { int u = a[0] + a[4] + b[0] + b[4], g = a[1] + a[5] + b[1] + b[5], r = a[2] + a[6] + b[2] + b[6]; c[x] = (byte)(((28784 * u - 22189 * g - 6596 * r + 131072) >> 18) + 128); c[x + 1] = (byte)(((28784 * r - 26145 * g - 2639 * u + 131072) >> 18) + 128); } }
        });
    }
    static byte Cut(int v) { return (byte)(v < 0 ? 0 : v > 255 ? 255 : v); }
    /// NV12 → BGRA，順便縮到 tw×th（每一點取範圍裡的平均）
    public static byte[] ToBgr(byte[] s, int w, int h, int tw, int th) {
        var o = new byte[tw * th * 4]; int uv = w * h;
        Parallel.For(0, th, y => {
            int y0 = (int)((long)y * h / th), y1 = Math.Max(y0 + 1, (int)((long)(y + 1) * h / th)); for (int x = 0; x < tw; x++) {
                int x0 = (int)((long)x * w / tw), x1 = Math.Max(x0 + 1, (int)((long)(x + 1) * w / tw)), sum = 0; for (int j = y0; j < y1; j++) for (int i = x0; i < x1; i++) sum += s[j * w + i]; int c = (sum / ((y1 - y0) * (x1 - x0)) - 16) * 76309, m = uv + (y0 + y1) / 2 / 2 * w + (x0 + x1) / 2 / 2 * 2; if (m + 1 >= s.Length) m = s.Length - 2; int u = s[m] - 128, v = s[m + 1] - 128, z = (y * tw + x) * 4;
                o[z] = Cut((c + 138438 * u + 32768) >> 16); o[z + 1] = Cut((c - 13975 * u - 34925 * v + 32768) >> 16); o[z + 2] = Cut((c + 117489 * v + 32768) >> 16); o[z + 3] = 255;
            }
        }); return o;
    }
}

/// 影片的後製：封面、轉 GIF、剪頭尾
static class Movie {
    static void Away<TR>(Func<TR> work, Action<TR> ok, Action<Exception> bad) { var d = System.Windows.Threading.Dispatcher.CurrentDispatcher; Task.Run(() => { try { var r = work(); d.BeginInvoke(new Action(() => ok(r))); } catch (Exception e) { d.BeginInvoke(new Action(() => bad(e))); } }); }
    public static void Run<TR>(Func<TR> work, Action<TR> ok, Action<Exception> bad) { Away(work, ok, bad); }
    /// 幾個時間點的畫面，寬最多 most
    public static List<BitmapSource> Stills(string f, IEnumerable<double> at, int most) {
        var l = new List<BitmapSource>(); using (var r = new MF.Reel(f, false)) foreach (double t in at) { long goal = (long)(t * 1e7), n; r.Seek(goal); byte[] d = null, x; while ((x = r.Next(MF.Reel.Video, out n)) != null) { if (d != null && n > goal + 200000) break; d = x; if (n >= goal - 200000) break; } if (d == null) continue; double k = Math.Min(1, most / (double)Math.Max(r.W, r.H)); int w = Math.Max(1, (int)(r.W * k)), h = Math.Max(1, (int)(r.H * k)); l.Add(Pic.Make(w, h, PixelFormats.Bgr32, MF.ToBgr(d, r.W, r.H, w, h))); } return l;
    }
    public static double Length(string f) { using (var r = new MF.Reel(f, false)) return r.Length / 1e7; }
    /// 每秒 15 張，寬度照設定
    public static void Gif(Item t, Action<Item> ok, Action<Exception> bad) {
        string from = t.File, to = Item.Fresh(T("file.record"), "gif"); int wide = Math.Max(160, Prefs.Int("gifWidth")); var home = t.Home; var thumb = t.Thumb; double len = t.Seconds;
        Away(() => {
            using (var r = new MF.Reel(from, false)) using (var g = new Gif(to)) { double k = Math.Min(1, wide / (double)r.W); int w = Math.Max(1, (int)Math.Round(r.W * k)), h = Math.Max(1, (int)Math.Round(r.H * k)); long at, slot = -1; byte[] d, hold = null; while ((d = r.Next(MF.Reel.Video, out at)) != null) { long n = hold == null ? 0 : at * 15 / 10000000; if (hold != null && n != slot) g.Add(MF.ToBgr(hold, r.W, r.H, w, h), w, h, slot * 100.0 / 15); slot = n; hold = d; } if (hold == null) throw new InvalidOperationException(T("err.empty")); g.Add(MF.ToBgr(hold, r.W, r.H, w, h), w, h, slot * 100.0 / 15); g.End(Math.Max(r.Length / 1e5, (slot + 1) * 100.0 / 15)); } return to;
        }, f => ok(new Item(f, Kind.gif) { Home = home, Thumb = thumb, Seconds = len }), e => { try { File.Delete(to); } catch (IOException) { } bad(e); });
    }
    /// 只留 a 到 b 秒，重新壓一次，才能從任何一格開始
    public static string Cut(string from, double a, double b) {
        string to = Item.Fresh(T("file.record"), "mp4"); long s = (long)(a * 1e7), e = (long)(b * 1e7);
        using (var r = new MF.Reel(from, false)) using (var ear = new MF.Reel(from, true)) using (var w = new MF.Tape(to, r.W, r.H, 30, ear.Sound)) {
            r.Seek(s); if (ear.Sound) ear.Seek(s); bool more = ear.Sound; long at, last = -1, heard = 0; byte[] d, hold = null;
            Action<long> sound = until => { while (more && heard < until) { long q; var x = ear.Next(MF.Reel.Audio, out q); if (x == null || q >= e) { more = false; break; } int skip = q < s ? (int)Math.Min(x.Length / 4, (s - q) * 48000 / 10000000) * 4 : 0, n = (int)Math.Min(x.Length - skip, Math.Max(0, (e - Math.Max(q, s)) * 48000 / 10000000) * 4); if (n > 0) { var y = new byte[n]; Array.Copy(x, skip, y, 0, n); w.Sound(y, n, Math.Max(q, s) - s); } heard = q - s; } };
            while ((d = r.Next(MF.Reel.Video, out at)) != null && at < e) {
                if (at < s - 200000) { hold = d; continue; } long n = Math.Max(0, at - s); if (last < 0) { if (hold != null && n > 400000) { w.Frame(hold, 0, n); last = 0; } else n = 0; }   // 開頭那一刻的畫面，可能是更早的那一格
                if (n <= last) continue; sound(n); w.Frame(d, n, 333333); last = n;
            }
            if (last < 0) { if (hold == null) throw new InvalidOperationException(T("err.empty")); w.Frame(hold, 0, e - s); } sound(long.MaxValue);
            w.End();
        } return to;
    }
}

/// 一格一格寫 GIF：只寫有變的那一塊，每格自己配 255 色
sealed class Gif : IDisposable {
    readonly FileStream f; readonly string path; byte[] before, waiting; Int32Rect box; double at; int wide, high; bool done;
    public Gif(string to) { path = to; f = new FileStream(to, FileMode.Create); }
    void Short(int n) { f.WriteByte((byte)n); f.WriteByte((byte)(n >> 8)); }
    /// when 是百分之一秒
    public void Add(byte[] d, int w, int h, double when) {
        if (before == null) { wide = w; high = h; var head = System.Text.Encoding.ASCII.GetBytes("GIF89a"); f.Write(head, 0, 6); Short(w); Short(h); f.WriteByte(0x70); f.WriteByte(0); f.WriteByte(0); f.WriteByte(0x21); f.WriteByte(0xFF); f.WriteByte(11); var n = System.Text.Encoding.ASCII.GetBytes("NETSCAPE2.0"); f.Write(n, 0, 11); f.WriteByte(3); f.WriteByte(1); Short(0); f.WriteByte(0); before = d; waiting = d; box = new Int32Rect(0, 0, w, h); at = when; return; }
        int x0 = w, y0 = h, x1 = -1, y1 = -1; for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { int i = (y * w + x) * 4; if (d[i] != before[i] || d[i + 1] != before[i + 1] || d[i + 2] != before[i + 2]) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; } } if (x1 < 0) return;
        Out(when); before = d; waiting = d; box = new Int32Rect(x0, y0, x1 - x0 + 1, y1 - y0 + 1); at = when;
    }
    public void End(double when) { Out(when); f.WriteByte(0x3B); done = true; }
    void Out(double until) {
        int delay = Math.Max(2, (int)(Math.Round(until) - Math.Round(at))); byte[] map; var pal = Palette(out map); f.WriteByte(0x21); f.WriteByte(0xF9); f.WriteByte(4); f.WriteByte(4); Short(Math.Min(65535, delay)); f.WriteByte(0); f.WriteByte(0); f.WriteByte(0x2C); Short(box.X); Short(box.Y); Short(box.Width); Short(box.Height); f.WriteByte(0x87); f.Write(pal, 0, 768); Squeeze(map);
    }
    /// 中位切割：把最寬的那一箱一直對半分到 256 箱
    byte[] Palette(out byte[] map) {
        int n = box.Width * box.Height; var count = new int[32768]; var sum = new long[32768 * 3]; var key = new ushort[n]; for (int y = 0, i = 0; y < box.Height; y++) for (int x = 0; x < box.Width; x++, i++) { int p = ((y + box.Y) * wide + x + box.X) * 4; int b = waiting[p], g = waiting[p + 1], r = waiting[p + 2], k = r >> 3 << 10 | g >> 3 << 5 | b >> 3; key[i] = (ushort)k; count[k]++; sum[k * 3] += r; sum[k * 3 + 1] += g; sum[k * 3 + 2] += b; }
        var used = new List<int>(); for (int k = 0; k < 32768; k++) if (count[k] > 0) used.Add(k); var all = used.ToArray(); var boxes = new List<int[]> { new[] { 0, all.Length } }; Func<int, int, int> part = (k, c) => c == 0 ? k >> 10 : c == 1 ? k >> 5 & 31 : k & 31; Func<int[], int[]> wide_ = q => { int best = 0, span = -1; for (int c = 0; c < 3; c++) { int lo = 99, hi = -1; for (int i = q[0]; i < q[1]; i++) { int v = part(all[i], c); if (v < lo) lo = v; if (v > hi) hi = v; } int s = (hi - lo) * (c == 1 ? 4 : c == 0 ? 3 : 2); if (s > span) { span = s; best = c; } } return new[] { best, span }; };
        var info = new List<int[]> { wide_(boxes[0]) }; var weight = new List<long> { n };
        while (boxes.Count < 256) {
            int at = -1; double top = 0; for (int i = 0; i < boxes.Count; i++) { if (boxes[i][1] - boxes[i][0] < 2) continue; double s = info[i][1] * Math.Pow(weight[i], .35); if (s > top) { top = s; at = i; } } if (at < 0) break; var q = boxes[at]; int ch = info[at][0]; Array.Sort(all, q[0], q[1] - q[0], Comparer<int>.Create((a, b) => { int d = part(a, ch) - part(b, ch); return d != 0 ? d : a - b; })); long half = weight[at] / 2, run = 0; int cut = q[0] + 1; for (int i = q[0]; i < q[1] - 1; i++) { run += count[all[i]]; cut = i + 1; if (run >= half) break; }
            long l = 0; for (int i = q[0]; i < cut; i++) l += count[all[i]]; var right = new[] { cut, q[1] }; boxes[at] = new[] { q[0], cut }; boxes.Add(right); weight.Add(weight[at] - l); weight[at] = l; info[at] = wide_(boxes[at]); info.Add(wide_(right));
        }
        var pal = new byte[768]; var where = new byte[32768]; for (int i = 0; i < boxes.Count; i++) { long r = 0, g = 0, b = 0, c = 0; for (int j = boxes[i][0]; j < boxes[i][1]; j++) { int k = all[j]; where[k] = (byte)i; c += count[k]; r += sum[k * 3]; g += sum[k * 3 + 1]; b += sum[k * 3 + 2]; } if (c > 0) { pal[i * 3] = (byte)(r / c); pal[i * 3 + 1] = (byte)(g / c); pal[i * 3 + 2] = (byte)(b / c); } } map = new byte[n]; for (int i = 0; i < n; i++) map[i] = where[key[i]]; return pal;
    }
    void Squeeze(byte[] d) {
        f.WriteByte(8); var next = new Dictionary<int, int>(5003); int size = 9, code = 258, bits = 0, held = 0, now = d[0]; var pack = new byte[255]; int n = 0; Action<int> put = c => { held |= c << bits; bits += size; while (bits >= 8) { pack[n++] = (byte)held; held >>= 8; bits -= 8; if (n == 255) { f.WriteByte(255); f.Write(pack, 0, 255); n = 0; } } };
        put(256); for (int i = 1; i < d.Length; i++) { int k = now << 8 | d[i], to; if (next.TryGetValue(k, out to)) { now = to; continue; } put(now); if (code < 4096) { next[k] = code++; if (code - 1 == 1 << size && size < 12) size++; } else { put(256); next.Clear(); size = 9; code = 258; } now = d[i]; }
        put(now); if (code == 1 << size && size < 12) size++; put(257); if (bits > 0) pack[n++] = (byte)held; if (n > 0) { f.WriteByte((byte)n); f.Write(pack, 0, n); } f.WriteByte(0);
    }
    public void Dispose() { f.Dispose(); if (!done) try { File.Delete(path); } catch (IOException) { } }
}
