using System;
using static Words;
using System.Collections.Generic;
using System.Collections.Specialized;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

enum Kind { image, video, gif }

/// 一張截圖或一段錄影。檔案先放在暫存資料夾，拖出去、儲存都用它；放超過一天就清掉
class Item {
    public readonly Kind Kind; readonly string path; public readonly double K; public BitmapSource Image, Thumb; public double Seconds; public Mon Home = Mon.Mouse;
    public BitmapSource Base; public List<Mark> Marks = new List<Mark>(); public Rect? Crop;   // 再打開標註時還能改
    Cat cat; public Cat Cat { get { return cat ?? (cat = Cat.Next()); } }   // 縮圖和釘上去的是同一隻
    Task writing = Task.FromResult(0);
    public Item(BitmapSource i, double k) { Kind = Kind.image; K = k; path = Fresh(T("file.shot"), Prefs.On("jpeg") ? "jpg" : "png"); Put(i); }
    public Item(string file, Kind kind) { Kind = kind; K = 1; path = file; }
    public void Put(BitmapSource i) { Image = i; Thumb = Pic.Thumb(i); var before = writing; writing = Task.Run(async () => { try { await before; } catch { } Pic.Write(i, K, path); }); }
    /// 檔案寫好了才給
    public string File { get { try { writing.Wait(); } catch (AggregateException e) { throw e.InnerException; } return path; } }
    public string Folder { get { return System.IO.Path.GetFileName(System.IO.Path.GetDirectoryName(path)); } } public bool Here { get { return System.IO.File.Exists(path); } }
    /// 收起來時放掉大圖，找回來時再從檔案讀
    public void Rest() { Image = null; Base = null; Marks = new List<Mark>(); Crop = null; }
    public void Wake() { if (Kind == Kind.image && Image == null) Image = Pic.Read(File); }

    public static string Fresh(string name, string ext) { string d = System.IO.Path.Combine(Prefs.Cache, Guid.NewGuid().ToString()); Directory.CreateDirectory(d); return System.IO.Path.Combine(d, name + " " + DateTime.Now.ToString("yyyy-MM-dd HH.mm.ss", CultureInfo.InvariantCulture) + "." + ext); }
    static DispatcherTimer broom;
    /// 打開時清一次，之後開著也每小時清一次
    public static void Tidy() { Sweep(); broom = new DispatcherTimer(DispatcherPriority.Background) { Interval = TimeSpan.FromHours(1) }; broom.Tick += delegate { Sweep(); }; broom.Start(); }
    /// 清掉放超過一天的。還在畫面上的縮圖、正在標註或剪的不動，錄影中也不清
    public static void Sweep() {
        if (Recorder.Running) return; var busy = new HashSet<string>(Shelf.Cards.Select(c => c.Item.Folder).Concat(Editor.All.Select(e => e.Item.Folder)).Concat(Trimmer.All.Select(t => t.Item.Folder))); Guid g;
        try { if (Directory.Exists(Prefs.Cache)) foreach (string d in Directory.GetDirectories(Prefs.Cache)) if (Guid.TryParse(System.IO.Path.GetFileName(d), out g) && !busy.Contains(System.IO.Path.GetFileName(d)) && DateTime.UtcNow - Directory.GetCreationTimeUtc(d) > TimeSpan.FromDays(1)) try { Directory.Delete(d, true); } catch (IOException) { } catch (UnauthorizedAccessException) { } } catch (IOException) { } catch (UnauthorizedAccessException) { }
        Shelf.Closed.RemoveAll(t => !t.Here);
    }

    public bool Copy() { try { if (Kind != Kind.image) return Clip.Files(File); Wake(); return Clip.Put(Image, System.IO.Path.GetExtension(path) == ".png" ? System.IO.File.ReadAllBytes(File) : Pic.Png(Image, K)); } catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { return false; } }
    public string Save() {
        try { string to = Prefs.Folder, stem = System.IO.Path.GetFileNameWithoutExtension(path), ext = System.IO.Path.GetExtension(path), f = System.IO.Path.Combine(to, stem + ext); for (int n = 2; System.IO.File.Exists(f); n++) f = System.IO.Path.Combine(to, stem + " (" + n + ")" + ext); System.IO.File.Copy(File, f); return f; }
        catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { App.Sorry(T("err.save", Prefs.FolderName), T("err.saveSay")); return null; }
    }
    public bool SaveAs() {
        string ext = System.IO.Path.GetExtension(path); var d = new Microsoft.Win32.SaveFileDialog { FileName = System.IO.Path.GetFileName(path), Filter = ext.Substring(1).ToUpperInvariant() + "|*" + ext, DefaultExt = ext, InitialDirectory = Prefs.Folder, OverwritePrompt = true }; if (d.ShowDialog() != true) return false;
        try { System.IO.File.Copy(File, d.FileName, true); return true; } catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { App.Sorry(T("err.save", System.IO.Path.GetFileName(System.IO.Path.GetDirectoryName(d.FileName))), T("err.saveSay")); return false; }
    }
}

/// 剪貼簿
static class Clip {
    static bool Try(Action f) { for (int i = 0; ; i++) try { f(); return true; } catch (Exception e) when (e is COMException || e is ExternalException) { if (i == 4) return false; System.Threading.Thread.Sleep(40); } }   // 別的程式正在用，等一下再試
    /// 一般的圖和 PNG 都放：PNG 留得住透明的地方
    public static bool Put(BitmapSource i, byte[] png) { var d = new DataObject(); d.SetData("PNG", new MemoryStream(png)); d.SetData(DataFormats.Bitmap, Pic.Flat(i)); return Try(() => Clipboard.SetDataObject(d, true)); }
    public static bool Files(params string[] l) { var c = new StringCollection(); c.AddRange(l); return Try(() => Clipboard.SetFileDropList(c)); }
    public static bool HasImage { get { bool y = false; Try(() => { var d = Clipboard.GetDataObject(); y = d != null && (d.GetDataPresent("PNG") || d.GetDataPresent(DataFormats.Bitmap) || d.GetDataPresent(DataFormats.Dib)); }); return y; } }
    static IDataObject Now() { IDataObject d = null; Try(() => d = Clipboard.GetDataObject()); return d; }
    public static BitmapSource Image() {
        var d = Now(); if (d == null) return null; try { var s = d.GetDataPresent("PNG") ? d.GetData("PNG") as MemoryStream : null; if (s != null) { s.Position = 0; var p = Pic.Read(s); if (p != null) return p; } } catch (Exception) { }
        try { using (var g = System.Windows.Forms.Clipboard.GetImage()) if (g != null) using (var m = new MemoryStream()) { g.Save(m, System.Drawing.Imaging.ImageFormat.Png); m.Position = 0; return Opaque(Pic.Read(m)); } } catch (Exception) { } return null;   // WPF 自己讀 DIB 常常讀成全透明，借 WinForms 的
    }
    /// 有些程式放進來的圖透明度全是 0：當成不透明
    static BitmapSource Opaque(BitmapSource i) { if (i == null || i.Format == System.Windows.Media.PixelFormats.Bgr32) return i; int w = i.PixelWidth, h = i.PixelHeight; var b = Pic.Bytes(i, new Int32Rect(0, 0, w, h)); for (int n = 3; n < b.Length; n += 4) if (b[n] != 0) return i; return Pic.Make(w, h, System.Windows.Media.PixelFormats.Bgr32, b); }
    /// 密碼管理程式標了「不要記錄」的，不碰
    public static bool Secret { get { var d = Now(); if (d == null) return false; foreach (string f in new[] { "ExcludeClipboardContentFromMonitorProcessing", "Clipboard Viewer Ignore" }) if (d.GetDataPresent(f)) return true; try { var s = d.GetDataPresent("CanIncludeInClipboardHistory") ? d.GetData("CanIncludeInClipboardHistory") as MemoryStream : null; if (s != null && s.Length >= 4) { var b = s.ToArray(); return BitConverter.ToInt32(b, 0) == 0; } } catch (Exception) { } return false; } }
    public static string[] Files() { string[] l = null; Try(() => l = Clipboard.ContainsFileDropList() ? Clipboard.GetFileDropList().Cast<string>().ToArray() : null); return l ?? new string[0]; }
    public static string Text() { string s = null; Try(() => s = Clipboard.ContainsText() ? Clipboard.GetText() : null); return s; }
}
