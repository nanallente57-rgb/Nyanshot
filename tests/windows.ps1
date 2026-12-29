# 在真的 Windows 上測：先用微軟的編譯器編，跑測試版的每一組，再像使用者那樣打開正式版，按快速鍵、框、錄、捲
# 會真的動到滑鼠鍵盤，也會清掉這台電腦的 Nyanshot 設定，所以只給 GitHub 的測試電腦用
# 分成幾份，各在一台電腦上跑：files（不動滑鼠的）、hands（測試版，動滑鼠）、real（正式版，像使用者那樣用）；後面加 150 的先把螢幕縮放調成 150%
param([Parameter(Mandatory)][string]$Out, [ValidateSet('files', 'hands', 'real', 'files150', 'hands150')][string]$Part = 'real')
if (-not $env:GITHUB_ACTIONS) { throw '只在 GitHub 的測試電腦上跑' }
$ErrorActionPreference = 'Stop'; $src = "$PSScriptRoot\..\windows"; New-Item $Out -ItemType Directory -Force | Out-Null; $Out = (Resolve-Path $Out).Path; $log = "$Out\結果.txt"; $script:bad = 0
$scale = if ($Part -match '150$') { '1.5' } else { '1' }; $Part = $Part -replace '150$'
function Say($s) { Write-Host $s; Add-Content $log $s -Encoding utf8 }
function Ok($s, $b, $more = '') { if (-not $b) { $script:bad++ }; Say ($(if ($b) { '✓ ' } else { '✗ ' }) + $s + $(if ($b) { '' } else { "　$more" })) }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text; using System.Threading;
public static class U {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] static extern void mouse_event(uint f, int x, int y, uint d, IntPtr e); [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, IntPtr e); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint a, uint v, IntPtr p, uint f);
    delegate bool E(IntPtr h, IntPtr p); [DllImport("user32.dll")] static extern bool EnumWindows(E e, IntPtr p); [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p); [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h); [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [StructLayout(LayoutKind.Sequential)] public struct R { public int L, T, Rt, B; } [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
    public static List<string> Windows(int id) { var l = new List<string>(); EnumWindows((h, p) => { uint q; GetWindowThreadProcessId(h, out q); if (q == id && IsWindowVisible(h)) { var s = new StringBuilder(200); GetWindowText(h, s, 200); R r; GetWindowRect(h, out r); l.Add(r.L + "," + r.T + "," + (r.Rt - r.L) + "," + (r.B - r.T) + "," + s); } return true; }, IntPtr.Zero); return l; }
    public static void Click(int x, int y, bool right) { SetCursorPos(x, y); Thread.Sleep(250); mouse_event(right ? 8u : 2u, 0, 0, 0, IntPtr.Zero); Thread.Sleep(60); mouse_event(right ? 16u : 4u, 0, 0, 0, IntPtr.Zero); Thread.Sleep(500); }
    public static void Drag(int x, int y, int tx, int ty) { SetCursorPos(x, y); Thread.Sleep(200); mouse_event(2u, 0, 0, 0, IntPtr.Zero); Thread.Sleep(60); for (int i = 1; i <= 20; i++) { SetCursorPos(x + (tx - x) * i / 20, y + (ty - y) * i / 20); Thread.Sleep(15); } Thread.Sleep(150); mouse_event(4u, 0, 0, 0, IntPtr.Zero); Thread.Sleep(500); }
    /// Ctrl+Alt+一個字母
    public static void Hot(char c) { foreach (byte k in new byte[] { 0x11, 0x12, (byte)c }) { keybd_event(k, 0, 0, IntPtr.Zero); Thread.Sleep(30); } foreach (byte k in new byte[] { (byte)c, 0x12, 0x11 }) { keybd_event(k, 0, 2, IntPtr.Zero); Thread.Sleep(30); } Thread.Sleep(900); }
}
'@
[U]::SetProcessDPIAware() | Out-Null
function Shot($name) { try { $b = [Windows.Forms.SystemInformation]::VirtualScreen; $i = New-Object Drawing.Bitmap $b.Width, $b.Height; $g = [Drawing.Graphics]::FromImage($i); $g.CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size); $i.Save("$Out\$name.png"); $g.Dispose(); $i.Dispose() } catch { Say "（拍不到畫面 $name：$_）" } }
$o = Get-CimInstance Win32_OperatingSystem; Say "$($o.Caption) $($o.Version)，.NET Framework $((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full').Version)，$((Get-Culture).Name)"
try { Set-DisplayResolution -Width 1920 -Height 1080 -Force } catch { Say '解析度維持原樣' }
if ($scale -ne '1') { [U]::SystemParametersInfo(0x9F, 2, [IntPtr]::Zero, 1) | Out-Null; Start-Sleep 3 }   # 比建議的大兩級＝150%
if (-not (Test-Path "$env:WINDIR\System32\mfreadwrite.dll")) { $r = Install-WindowsFeature Server-Media-Foundation; Say "Windows Server 沒有附影片元件，裝上：$($r.ExitCode)" }   # 一般的 Windows 10、11 本來就有

if ($Part -eq 'real') { & "$src\build.ps1" *>&1 | Tee-Object "$Out\編譯.txt"; Copy-Item "$src\build\Nyanshot.exe" $Out } else { & "$src\build.ps1" -SelfTest *>&1 | Tee-Object "$Out\編譯.txt" }; Ok '編譯' $true
if ($Part -eq 'files') { python "$PSScriptRoot\words.py"; Ok '文字表' ($LASTEXITCODE -eq 0) }

# 測試版：不動滑鼠的可以一起跑，會動滑鼠的輪流
function Start-Step($step) { $at = "$Out\$step"; New-Item $at -ItemType Directory -Force | Out-Null; $env:NYANSHOT_OUT = $at; $env:NYANSHOT_HOME = "$env:TEMP\ns\$step"; Start-Process "$src\build\NyanshotTest.exe" $step -PassThru }
function Wait-Step($step, $p) { if (-not $p.WaitForExit(150000)) { Shot "卡住-$step"; $p.Kill(); Ok "$step 有跑完" $false '兩分半還沒結束' }; $f = "$Out\$step\$step.txt"; $t = if (Test-Path $f) { Get-Content $f -Encoding utf8 } else { @() }; $t | ForEach-Object { Say "   $_" }; if ($t -notcontains "縮放 $scale") { Ok "縮放是 $scale" $false "$($t | Select-Object -First 1)" }; Ok "測試 $step" (($t -match '^通過').Count -gt 0 -and -not ($t -match '✗')) '上面有沒過的，或沒有結果' }
$env:NYANSHOT_SEEN = '1'
if ($Part -eq 'files') { $a = Start-Step 'stitch'; $b = Start-Step 'logic'; Wait-Step 'logic' $b; Wait-Step 'stitch' $a; $a = Start-Step 'movie'; Wait-Step 'movie' $a; New-Item "$Out\show" -ItemType Directory -Force | Out-Null; Copy-Item "$Out\movie\錄影.mp4" "$Out\show" -ErrorAction Ignore; $a = Start-Step 'show'; Wait-Step 'show' $a }
if ($Part -eq 'hands') { foreach ($s in 'hands', 'hands2') { $a = Start-Step $s; Wait-Step $s $a } }
$env:NYANSHOT_SEEN = $env:NYANSHOT_HOME = $null; Remove-Item "$Out\show\錄影.mp4" -ErrorAction Ignore
function Finish { Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = (Get-Date).AddMinutes(-20) } -ErrorAction Ignore | Where-Object { $_.Message -match 'Nyanshot' } | Select-Object -First 5 | ForEach-Object { Ok 'Windows 沒有記到錯誤' $false $_.Message }; Say "$(if ($script:bad) { "有 $($script:bad) 項沒過" } else { '全部通過' })"; exit [int]($script:bad -gt 0) }
if ($Part -ne 'real') { Finish }

# 正式版，像使用者那樣用
$cache = "$env:LOCALAPPDATA\Nyanshot\Captures"; $set = "$env:APPDATA\Nyanshot\settings.txt"; function Made($ext) { @(Get-ChildItem $cache -Recurse -Filter "*.$ext" -ErrorAction Ignore | Sort-Object LastWriteTime) }
function Until($sec, $f) { $end = (Get-Date).AddSeconds($sec); while (-not (& $f)) { if ((Get-Date) -gt $end) { return $false }; Start-Sleep -Milliseconds 200 }; $true }
function Size($f) { $i = [Drawing.Image]::FromFile($f.FullName); $s = "$($i.Width)x$($i.Height)"; $i.Dispose(); $s }
$app = "$env:TEMP\下載 測試\Nyanshot.exe"; New-Item (Split-Path $app) -ItemType Directory -Force | Out-Null; Copy-Item "$src\build\Nyanshot.exe" $app; Remove-Item (Split-Path $set), (Split-Path $cache) -Recurse -Force -ErrorAction Ignore   # 路徑有中文和空格
$p = Start-Process $app -PassThru; for ($k = 0; $k -lt 20 -and -not [U]::Windows($p.Id).Count; $k++) { Start-Sleep 1 }; Start-Sleep 2; Shot '1-第一次打開'; $p.Refresh(); Ok '打得開，也有設定檔' (-not $p.HasExited -and (Test-Path $set)) "結束了：$($p.HasExited)"
if (-not $p.HasExited) { Say "   記憶體 $([int]($p.PrivateMemorySize64 / 1MB)) MB，檔案 $([math]::Round((Get-Item $app).Length / 1KB)) KB"; $c = $p.TotalProcessorTime; Start-Sleep 8; $p.Refresh(); Say "   閒著 8 秒用掉 $([int]($p.TotalProcessorTime - $c).TotalMilliseconds) 毫秒的處理器"; try {
    $w = [U]::Windows($p.Id); $q = "$($w | Select-Object -First 1)".Split(','); if ($w.Count -eq 1) { [U]::Click([int]$q[0] + [int]($q[2] / 2), [int]$q[1] + [int]($q[3] / 2), $false); Start-Sleep 1; [Windows.Forms.SendKeys]::SendWait('{ESC}'); Start-Sleep 1 }; Ok '第一次打開有一張說明，關得掉' ($w.Count -eq 1 -and [int]$q[0] -gt 1400 -and [U]::Windows($p.Id).Count -eq 0) ($w -join ' | ')
    # Ctrl+Alt+A 框一塊；縮圖自己不會被拍進下一張
    [U]::Hot('A'); Shot '2-框選'; [U]::Drag(500, 300, 900, 560); $y = Until 5 { (Made png).Count -eq 1 }; Start-Sleep 1; Shot '2-截完'; Ok 'Ctrl+Alt+A 拖一塊就截好' ($y -and (Size (Made png)[0]) -eq '400x260') "$((Made png).Count) 張"
    $w = [U]::Windows($p.Id); Ok '左下角有縮圖' ($w.Count -ge 1) ($w -join ' | '); $q = $w[0].Split(','); [U]::Hot('A'); [U]::Drag([int]$q[0] - 10 + 12, [int]$q[1], [int]$q[0] + [int]$q[2], [int]$q[1] + [int]$q[3] - 20); $y = Until 5 { (Made png).Count -eq 2 }; Start-Sleep 1; Ok '從縮圖上面開始框也可以' $y
    if ($y) { $i = New-Object Drawing.Bitmap (Made png)[1].FullName; $n = 0; for ($x = 0; $x -lt $i.Width; $x += 9) { for ($z = 0; $z -lt $i.Height; $z += 9) { $e = $i.GetPixel($x, $z); if ($e.R -gt 235 -and $e.G -gt 215 -and $e.B -lt 235 -and $e.B -gt 170) { $n++ } } }; $i.Save("$Out\2-縮圖那塊.png"); $i.Dispose(); Say "   縮圖那塊有 $n 點像貓的紙" }
    # 複製、釘上去
    [Windows.Forms.Clipboard]::SetText('hello from the clipboard'); for ($k = 0; $k -lt 10; $k++) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }; $n = [U]::Windows($p.Id).Count; [U]::SetCursorPos(1200, 400) | Out-Null; [U]::Hot('P'); for ($k = 0; $k -lt 20; $k++) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }; Shot '3-釘剪貼簿'; $w = [U]::Windows($p.Id); Ok 'Ctrl+Alt+P 把剪貼簿釘在畫面上' ($w.Count -eq $n + 1) ($w -join ' | '); [Windows.Forms.SendKeys]::SendWait('%'); [U]::Click(1200, 400, $false); [Windows.Forms.SendKeys]::SendWait('{ESC}'); Start-Sleep 1; Ok 'Esc 關掉' ([U]::Windows($p.Id).Count -eq $n)
    # 錄影：多合一 → 錄影 → 開始；錄四秒，再按一次工作列的貓太難點，用快速鍵設定好的
    Stop-Process $p -Force; Start-Sleep 1; Add-Content $set "key.record=3,55`nkey.scroll=3,62`nkey.screen=3,46" -Encoding ascii; $p = Start-Process $app -PassThru; Start-Sleep 4
    [U]::Hot('L'); [U]::Drag(300, 200, 941, 601); Start-Sleep 1; Shot '4-錄影控制列'; [Windows.Forms.SendKeys]::SendWait('{ENTER}'); Start-Sleep 1; for ($k = 0; $k -lt 40; $k++) { [U]::SetCursorPos(350 + $k * 12, 300 + ($k % 9) * 20) | Out-Null; Start-Sleep -Milliseconds 80 }; Shot '4-錄影中'; [U]::Hot('L'); $y = Until 15 { (Made mp4).Count -eq 1 }; Start-Sleep 3; Shot '4-錄完'; $f = Made mp4; Ok '框一塊錄影，停下來有檔案' ($y -and $f[0].Length -gt 20kb) "$($f.Count) 個 $($f[0].Length)"; if ($y) { Copy-Item $f[0].FullName "$Out\4-錄影.mp4" }
    # 長截圖：Edge 打開一個長網頁，讓它自己捲到底
    $html = "$env:TEMP\long.html"; $r = New-Object Random 5; $s = 1..160 | ForEach-Object { "<p style='margin:0 0 14px'>$_ · $($r.Next()) The quick brown fox $($r.Next()) 長截圖的測試 $($r.Next())</p>" }; Set-Content $html "<meta charset=utf-8><title>long</title><body style='margin:0;font:17px/1.6 Segoe UI'><div style='position:fixed;top:0;left:0;right:0;height:56px;background:#246;color:#fff;padding:12px'>fixed header</div><div style='padding:90px 24px 24px'>$($s -join '')</div>" -Encoding utf8
    $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1; Start-Process $edge '--no-first-run', '--no-default-browser-check', "--user-data-dir=$env:TEMP\edge", '--window-position=200,40', '--window-size=1000,900', "--app=file:///$($html -replace '\\', '/')"; Start-Sleep 9; Shot '5-網頁'
    [U]::Hot('S'); [U]::Drag(230, 90, 1160, 850); [Windows.Forms.SendKeys]::SendWait('{ENTER}'); Start-Sleep 1; Shot '5-長截圖開始'; $n = (Made png).Count; $w = [U]::Windows($p.Id); $w | ForEach-Object { Say "   視窗 $_" }; $b = @($w | Where-Object { $v = $_.Split(','); [int]$v[2] -gt 300 -and [int]$v[2] -lt 900 -and [int]$v[3] -lt 100 }); Ok '長截圖的控制列有出來' ($b.Count -eq 1) "$($b.Count)"
    if ($b.Count) { $v = $b[0].Split(','); [U]::Click([int]$v[0] + [int]$v[2] - 170, [int]$v[1] + 26, $false); Start-Sleep 3; Shot '5-自動捲'; $y = Until 60 { (Made png).Count -eq $n + 1 }; Start-Sleep 1; Shot '5-捲完'; Ok '網頁自動捲到底，接成一張' $y; if ($y) { $f = (Made png)[-1]; Say "   $(Size $f)"; Copy-Item $f.FullName "$Out\5-長截圖.png"; Ok '夠長' ([int](Size $f).Split('x')[1] -gt 5000) (Size $f) } }
    Get-Process msedge -ErrorAction Ignore | Stop-Process -Force
    # 右下角的貓、重開、只有一個
    Start-Process $app; Start-Sleep 3; Shot '6-再打開一次'; Ok '再打開一次，不會變兩個，會開設定' (@(Get-Process Nyanshot -ErrorAction Ignore).Count -eq 1 -and [bool]([U]::Windows($p.Id) -match 'Nyanshot .+')) (([U]::Windows($p.Id)) -join ' | ')
    $p.Refresh(); Ok '從頭到尾沒有掉' (-not $p.HasExited); Say "   記憶體 $([int]($p.PrivateMemorySize64 / 1MB)) MB"; Stop-Process $p -Force
} catch { Shot '出錯'; Ok '真的操作一遍' $false "$_ $($_.ScriptStackTrace)" } }
Finish
