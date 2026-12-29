using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Web.Script.Serialization;
using System.Windows.Input;
using System.Windows.Media;

/// 介面的四種語言。文字和 Mac 版讀同一份 Resources/words.json；Windows 說法不同的放在 windows/words.json，蓋過去
static class Words {
    public static readonly string[] Codes = { "zh-Hant", "zh-Hans", "en", "ja" }, Names = { "Traditional Chinese", "Simplified Chinese", "English", "Japanese" };   // 順序和文字表一樣；語言的選擇一律用英文
    static readonly Dictionary<string, string[]> all = Read("words.json"); public static int Now { get; private set; } static FontFamily font;
    static Dictionary<string, string[]> Read(string f) { using (var r = new StreamReader(typeof(Words).Assembly.GetManifestResourceStream(f))) return ((Dictionary<string, object>)new JavaScriptSerializer().DeserializeObject(r.ReadToEnd())).ToDictionary(p => p.Key, p => ((object[])p.Value).Cast<string>().ToArray()); }
    static Words() { foreach (var p in Read("words.win.json")) all[p.Key] = p.Value; Now = 2; }
    /// 設定裡選的，或照系統的語言猜；四種以外的用英文
    public static void Refresh() { int i = Array.IndexOf(Codes, Prefs.Text("lang")); Now = i >= 0 ? i : Guess(CultureInfo.CurrentUICulture.Name); font = null; }
    public static int Guess(string s) { s = s.ToLowerInvariant(); if (s.StartsWith("zh")) return !s.Contains("hans") && (s.Contains("hant") || s.EndsWith("-tw") || s.EndsWith("-hk") || s.EndsWith("-mo")) ? 0 : 1; return s.StartsWith("ja") ? 3 : 2; }
    /// 同一個漢字，各地的寫法不同，所以字型跟著語言
    public static FontFamily Font { get { return font ?? (font = new FontFamily("Segoe UI, " + new[] { "Microsoft JhengHei UI, Microsoft JhengHei, Yu Gothic UI, Microsoft YaHei UI", "Microsoft YaHei UI, Microsoft YaHei, Microsoft JhengHei UI, Yu Gothic UI", "Microsoft JhengHei UI, Microsoft YaHei UI, Yu Gothic UI", "Yu Gothic UI, Meiryo UI, Microsoft JhengHei UI, Microsoft YaHei UI" }[Now] + ", PMingLiU")); } }
    /// 查文字表；{0} 換成後面給的
    public static string T(string id, object a = null) { string s = all[id][Now]; return a == null ? s : s.Replace("{0}", a.ToString()); }
}

/// 設定。一行一項，放在 %APPDATA%\Nyanshot
static class Prefs {
    static readonly Dictionary<string, string> kept = new Dictionary<string, string>(), usual = new Dictionary<string, string> {
        { "sound", "1" }, { "card", "1" }, { "card.rec", "1" }, { "dragShut", "1" }, { "auto", "0" }, { "cats", "1" }, { "pinCat", "1" }, { "wait", "5" }, { "shadow", "1" }, { "fps", "30" }, { "recCursor", "1" }, { "clicks", "1" }, { "gifWidth", "960" }, { "markColor", "0" }, { "markSize", "2" }, { "cat", "0" },
        { "key.area", Key(System.Windows.Input.Key.A) }, { "key.all", Key(System.Windows.Input.Key.Z) }, { "key.clip", Key(System.Windows.Input.Key.P) } };
    static string Key(Key k) { return (int)(ModifierKeys.Control | ModifierKeys.Alt) + "," + (int)k; }
    /// 測試版把設定和截圖放在別的地方，才不會碰到真的
    #if SELFTEST
    static readonly string elsewhere = Environment.GetEnvironmentVariable("NYANSHOT_HOME");
    #else
    const string elsewhere = null;
    #endif
    static string Home(Environment.SpecialFolder f) { return elsewhere ?? Path.Combine(Environment.GetFolderPath(f), "Nyanshot"); }
    public static string Settings { get { return Path.Combine(Home(Environment.SpecialFolder.ApplicationData), "settings.txt"); } }
    /// 還沒儲存的截圖和錄影
    public static string Cache { get { return Path.Combine(Home(Environment.SpecialFolder.LocalApplicationData), "Captures"); } }
    public static bool First { get; private set; }
    public static void Load() { kept.Clear(); try { First = !File.Exists(Settings); if (!First) foreach (string l in File.ReadAllLines(Settings, Encoding.UTF8)) { int i = l.IndexOf('='); if (i > 0) kept[l.Substring(0, i)] = l.Substring(i + 1); } } catch (IOException) { } catch (UnauthorizedAccessException) { } if (First) Save(); }
    static void Save() {
        try { Directory.CreateDirectory(Path.GetDirectoryName(Settings)); string t = Settings + ".new"; File.WriteAllLines(t, kept.OrderBy(p => p.Key, StringComparer.Ordinal).Select(p => p.Key + "=" + p.Value), new UTF8Encoding(false)); if (File.Exists(Settings)) File.Replace(t, Settings, null); else File.Move(t, Settings); } catch (IOException) { } catch (UnauthorizedAccessException) { }
    }
    public static string Text(string k) { string v; return kept.TryGetValue(k, out v) || usual.TryGetValue(k, out v) ? v : ""; }
    public static bool On(string k) { return Text(k) == "1"; }
    public static int Int(string k) { int n; return int.TryParse(Text(k), NumberStyles.Integer, CultureInfo.InvariantCulture, out n) ? n : 0; }
    public static void Set(string k, string v) { if (Text(k) == v && kept.ContainsKey(k)) return; kept[k] = v.Replace("\r", "").Replace("\n", ""); Save(); }
    public static void Set(string k, bool v) { Set(k, v ? "1" : "0"); } public static void Set(string k, int v) { Set(k, v.ToString(CultureInfo.InvariantCulture)); }
    public static void Forget(string k) { if (kept.Remove(k)) Save(); }

    public static string Folder { get { string f = Text("folder"); return f != "" && Directory.Exists(f) ? f : Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory); } }
    public static string FolderName { get { string f = Text("folder"); if (f == "" || !Directory.Exists(f)) return Words.T("desktop"); string n = Path.GetFileName(f.TrimEnd('\\', '/')); return n == "" ? f : n; } }

    /// 上次框的區域，螢幕左上角起算
    public static System.Windows.Rect? Last(Mon m) {
        var p = Text("last." + m.Id).Split(','); if (p.Length != 4) return null; var v = new double[4]; for (int i = 0; i < 4; i++) if (!double.TryParse(p[i], NumberStyles.Float, CultureInfo.InvariantCulture, out v[i])) return null;
        if (v[2] < 1 || v[3] < 1) return null; var r = System.Windows.Rect.Intersect(new System.Windows.Rect(v[0], v[1], v[2], v[3]), new System.Windows.Rect(0, 0, m.Area.Width, m.Area.Height)); return r.IsEmpty || r.Width < 8 || r.Height < 8 ? (System.Windows.Rect?)null : r;
    }
    public static void Remember(System.Windows.Rect r, Mon m) { Set("last." + m.Id, string.Join(",", new[] { r.X, r.Y, r.Width, r.Height }.Select(x => ((int)Math.Round(x)).ToString(CultureInfo.InvariantCulture)))); Set("lastScreen", m.Id); }
}
