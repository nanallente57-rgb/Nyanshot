using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

/// 長截圖的拼接：一張一張給，往下捲多少就接多少。每一列切成幾段比對，所以旁邊固定不動的選單、會動的小圖都不影響
class Stitch {
    public enum State { good, still, lost, full }
    const int S = 24, Most = 40000; readonly int w, h; readonly long limit; byte[] prev; ulong[] sums; bool[] flat; long pos, len; int foot; readonly List<byte[]> parts = new List<byte[]>();
    readonly int sw, step; readonly List<byte[]> small = new List<byte[]>(); long smallAt;
    /// tiny 是小預覽的寬
    public Stitch(int width, int height, int tiny = 136) { w = width; h = height; limit = Math.Max(h, Math.Min(Most, 110000000L / w)); step = Math.Max(1, w / tiny); sw = w / step; }
    public long Length { get { return prev == null ? 0 : Math.Max(len, pos + h); } } public bool Full { get { return len >= limit; } }

    /// 一列切成 S 段，各算一個數字；整段同一個顏色的另外記，那種看不出有沒有移動
    unsafe void Measure(byte[] d, out ulong[] a, out bool[] f) {
        var x = new ulong[h * S]; var y = new bool[h * S]; System.Threading.Tasks.Parallel.For(0, h, r => { fixed (byte* p = d) { uint* q = (uint*)p + (long)r * w; for (int s = 0; s < S; s++) { int l = w * s / S, e = w * (s + 1) / S; uint first = l < e ? q[l] & 0xFFFFFF : 0; bool same = true; ulong n = 1469598103934665603; for (int i = l; i < e; i++) { uint c = q[i] & 0xFFFFFF; same &= c == first; n = (n ^ c) * 1099511628211; } x[r * S + s] = n; y[r * S + s] = same; } } }); a = x; f = y;
    }
    /// 給下一張（BGRA）。給了就歸這裡管，外面別再改
    public State Add(byte[] d) {
        ulong[] a; bool[] f; Measure(d, out a, out f); if (prev == null) { Take(d, a, f); return State.good; } if (Full) return State.full;
        int changed = 0, solid = 0; for (int i = 0; i < a.Length; i++) { if (f[i] && flat[i] && a[i] == sums[i]) continue; solid++; if (a[i] != sums[i]) changed++; } if (changed == 0) return State.still;
        int head = 0, tail = 0; while (head < h && Same(a, head)) head++; while (tail < h - head && Same(a, h - 1 - tail)) tail++; int dy = Shift(a, f, head, tail); if (dy == 0) { if (changed * 5 > solid * 2) return State.lost; Take(d, a, f); return State.still; }   // 只有一小塊在動（影片、游標）不算捲
        int low = Math.Max(tail, foot); foot = tail; long at = pos + dy;
        if (dy > 0) { Keep(prev, pos, Math.Min(at + head, pos + h)); Keep(d, at, at + h - low); } pos = at; Take(d, a, f); return Full ? State.full : State.good;
    }
    void Take(byte[] d, ulong[] a, bool[] f) { prev = d; sums = a; flat = f; }
    bool Same(ulong[] a, int y) { for (int s = 0; s < S; s++) if (a[y * S + s] != sums[y * S + s]) return false; return true; }

    /// 往下捲了幾列；看不出來回 0。head、tail 是上下完全沒變的列數，不拿來比。先投票找幾個候選，再看哪一個最說得通
    int Shift(ulong[] a, bool[] f, int head, int tail) {
        var votes = new Dictionary<int, int>();
        for (int s = 0; s < S; s++) {
            var where = new Dictionary<ulong, List<int>>(); for (int y = 0; y < h; y++) { int i = y * S + s; if (flat[i]) continue; List<int> l; if (!where.TryGetValue(sums[i], out l)) where[sums[i]] = l = new List<int>(2); if (l.Count < 9) l.Add(y); }
            for (int y = 0; y < h; y++) { int i = y * S + s; List<int> l; if (f[i] || a[i] == sums[i] || !where.TryGetValue(a[i], out l) || l.Count > 8) continue; foreach (int o in l) { int d = o - y, n; votes.TryGetValue(d, out n); votes[d] = n + 1; } }
        }
        votes.Remove(0); int best = 0; double top = 0; for (int k = 0; k < 6 && votes.Count > 0; k++) {
            int d = 0, n = 0; foreach (var v in votes) if (v.Value > n || v.Value == n && Math.Abs(v.Key) < Math.Abs(d)) { n = v.Value; d = v.Key; } votes.Remove(d); if (n < 6) break;
            int all = 0, hit = 0; for (int y = Math.Max(head, head - d); y < Math.Min(h - tail, h - tail - d); y++) for (int s = 0; s < S; s++) { int i = y * S + s, j = (y + d) * S + s; if (a[i] == sums[i] || f[i] && flat[j]) continue; all++; if (a[i] == sums[j]) hit++; }
            double r = all == 0 ? 0 : hit / (double)all; if (hit >= 6 && r > .55 && r > top + .02) { top = r; best = d; }
        } return best;
    }
    /// 把這一張裡到文件第 to 列為止的、還沒收過的收進來
    void Keep(byte[] d, long at, long to) {
        to = Math.Min(to, limit); if (to <= len) return; int y = (int)Math.Max(0, len - at), n = (int)(to - at) - y; if (n <= 0) return; var b = new byte[(long)n * w * 4]; Buffer.BlockCopy(d, y * w * 4, b, 0, b.Length); parts.Add(b); len += n;
        for (; smallAt < len; smallAt += step) { int r = (int)(smallAt - (len - n)); var l = new byte[sw * 4]; for (int x = 0; x < sw; x++) { int u = 0, g = 0, v = 0; for (int i = 0; i < step; i++) { int p = (r * w + x * step + i) * 4; u += b[p]; g += b[p + 1]; v += b[p + 2]; } l[x * 4] = (byte)(u / step); l[x * 4 + 1] = (byte)(g / step); l[x * 4 + 2] = (byte)(v / step); } small.Add(l); }
    }
    /// 最新接上的那一段，縮小的；most 是最多幾列
    public BitmapSource Tail(int most) { int n = Math.Min(most, small.Count); if (n < 1) return null; var b = new byte[n * sw * 4]; for (int i = 0; i < n; i++) Buffer.BlockCopy(small[small.Count - n + i], 0, b, i * sw * 4, sw * 4); return Pic.Make(sw, n, PixelFormats.Bgr32, b); }
    /// 收尾：固定在下面的那一條留最後一次
    public BitmapSource End() {
        if (prev == null) return null; Keep(prev, pos, pos + h); if (len < 1) return null; var i = new WriteableBitmap(w, (int)len, 96, 96, PixelFormats.Bgr32, null); int y = 0; for (int k = 0; k < parts.Count; k++) { int n = parts[k].Length / 4 / w; i.WritePixels(new Int32Rect(0, y, w, n), parts[k], w * 4, 0); y += n; parts[k] = null; } parts.Clear(); prev = null; i.Freeze(); return i;
    }
}
