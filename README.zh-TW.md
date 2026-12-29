<img src="docs/images/icon.png" width="96" alt="">

# Nyanshot

[English](README.md) | Traditional Chinese | [Simplified Chinese](README.zh-CN.md) | [Japanese](README.ja.md)

Mac 和 Windows 的截圖、錄影 App。截好的圖會裝進一個貓貓框，停在螢幕角落。可以直接拖進聊天視窗、點開來標註，或是釘在畫面上對照。

![框選一張照片，左下角出現橘貓框，再把它拖進聊天視窗](docs/images/zh-Hant/demo.gif)

<sub>貓貓框、選取框和按鈕都是 App 真正的畫面，後面的桌面和聊天視窗是畫的。這一頁的圖都是 Mac 版。</sub>

Mac 版需要 macOS 26 以上和 Apple 晶片，下載 1.5 MB。Windows 版需要 Windows 10（2004 以後）或 11，是一個 0.5 MB 的檔案。都是免費的。

我覺得截圖軟體把截圖做好就夠了，所以這裡沒有 OCR、翻譯和雲端。要讀圖裡的字，可以用我的另一個 App [Caterpret](https://github.com/nanallente57-rgb/Caterpret)，它會讀公式，也會翻譯螢幕上的文字。兩個一起開，快速鍵不會衝突。

## 安裝

### Mac

下載[最新版](../../releases/latest)的 `Nyanshot.zip`，解壓縮後把 Nyanshot 拖到「應用程式」。

第一次打開會被 macOS 擋下來，到「系統設定 › 隱私權與安全性」按「強制打開」就可以了（[蘋果的說明](https://support.apple.com/zh-tw/102445)）。

接著它會請你在「螢幕與系統錄音」打開 Nyanshot。打開之後它會自己重新啟動。

### Windows

下載[最新版](../../releases/latest)的 `Nyanshot.exe`，放在哪裡都可以，直接打開，不用安裝。Windows 如果跳出警告，按「其他資訊」，再按「仍要執行」。

貓在工作列右邊，看不到的話按那裡的箭頭。

## 使用

| Mac | Windows | |
|---|---|---|
| ⌃⌘A | Ctrl+Alt+A | 拖曳選一塊區域。按空白鍵改成選視窗，按 Esc 取消 |
| ⌃⌘Z | Ctrl+Alt+Z | 先把框調好，再選要截圖、長截圖、倒數還是錄影。會記得上次框的位置 |
| ⌃⌘P | Ctrl+Alt+P | 把剪貼簿裡的圖片或文字釘在畫面上 |

用第二組的話，框會留在畫面上慢慢調，下面有一排按鈕：

![框好的照片，下面一排按鈕：全螢幕、視窗、長截圖、倒數、錄影、尺寸、截圖](docs/images/zh-Hant/bar.png)

其他功能在貓裡面（Mac 在選單列，Windows 在工作列），也都可以在設定裡指定快速鍵。Nyanshot 開著的時候會獨佔這些組合，別的 App 如果用同一組會沒有反應。

要截打開的選單或正在播的影片，先在設定裡打開「定住畫面」，按下快速鍵時畫面就會停住。Windows 版一定會停住，不用設定。

### 角落的貓貓框

截完的圖會停在螢幕角落，框的形狀照著圖的比例。貓有六種，輪流出現。

![六個貓貓框：橘貓、白貓、三花、黑貓、灰貓、暹羅，裡面是照片、圖表、地圖、夜景、對話和食譜](docs/images/cats.png)

滑鼠移上去有拷貝、儲存、標註和釘選，點圖片的空白處就會打開標註。不要的按叉叉，Mac 也可以用兩指往螢幕邊緣掃掉。收錯了可以從貓的選單找回來。圖預設存到桌面，可以在設定裡換。

### 釘在畫面上

要對照的圖可以連框一起釘在最上面。剪貼簿裡的圖片和文字也可以，按第三組快速鍵。

![文件上釘著四樣東西：清楚的地圖、調淡的照片、一張寫著訂位時間的便條、一顆收起來的黑貓頭](docs/images/zh-Hant/pins.png)

拉邊緣可以縮放，右上角那排貓腳印是調透明度的，腳印越少越淡。點貓頭會收成一顆頭，再點一次就打開。

### 標註

![標註視窗：地圖上有箭頭、圓圈、編號、文字和馬賽克](docs/images/zh-Hant/edit.png)

工具都有單鍵：`V` 選取、`K` 裁切、`R` 方框、`F` 實心方框、`E` 圓圈、`A` 箭頭、`L` 直線、`T` 文字、`P` 馬賽克、`C` 編號、`D` 畫筆、`M` 螢光筆。`` ` `` 和 `+` 調粗細，⌘C（Windows 是 Ctrl+C）拷貝整張並關閉。

### 長截圖

![左邊框住網頁會捲動的部分，右邊是接好的長圖](docs/images/zh-Hant/long.png)

框住會捲動的部分，然後往下捲。捲太快會接不起來，這時候它會請你往回捲一點。

也可以按「自動捲」讓它替你捲到底。滑鼠在框裡才會捲，移出去就暫停，按 esc 停下，已經接好的會留著。

在 Mac 上，自動捲要控制別的 App，所以得先在系統設定給它權限，第一次按的時候會告訴你怎麼給：

- **允許所有 App**：加一次就好，但這等於讓它控制整部 Mac。
- **只允許你挑的 App**：例如只加 Safari，其他 App 它動不了。你的 macOS 有這個功能才會出現這個選項。

自己捲的話，都不用給。Windows 沒有這種權限，按下去就會捲。

### 錄影

![錄影的按鈕：麥克風、系統聲音、滑鼠、點擊圈、GIF、錄影](docs/images/zh-Hant/record.png)

可以錄成影片或 GIF，要不要錄麥克風和系統聲音都能選。影片錄完可以剪頭尾，也可以再轉成 GIF。

### 語言

介面有正體中文、簡體中文、英文和日文，預設跟著系統。

## 隱私

Nyanshot 不連網路，也不寫使用紀錄。Mac 版在沙盒裡執行，連網路權限都沒有。

還沒儲存的截圖和錄影，超過一天就刪掉。

| | Mac | Windows |
|---|---|---|
| 還沒儲存的 | `~/Library/Caches/app.nyanshot.Nyanshot` | `%LOCALAPPDATA%\Nyanshot` |
| 設定 | `~/Library/Containers/app.nyanshot.Nyanshot` | `%APPDATA%\Nyanshot` |

不想用了，先關掉登入時打開的設定，再把 App 和這兩個資料夾刪掉。

麥克風要等你在錄影時打開它才會問。控制其他 App 的權限只有「自動捲」會用到，按下去才會問。

## 還沒測完的

我只有一個螢幕，所以多個螢幕沒測過。自動捲「只允許你挑的 App」也還沒實際用過。我用的是 macOS 27，macOS 26 還沒試過。

Windows 版在我的 Windows 11 電腦，還有 GitHub 的 Windows Server 2022、2025 上測過，Windows 10 還沒試過。

碰到問題請開 [issue](../../issues)。

## 編譯

```bash
zsh build.sh
```

需要 Xcode Command Line Tools。Windows 版、測試和檔案說明在 [docs/building.md](docs/building.md)（英文）。

## 授權

[GPL-3.0](LICENSE)，因為 Mac 版的長截圖拼接和 GIF 用了 [macshot](https://github.com/sw33tLie/macshot) 的程式碼（[詳細](THIRD_PARTY_LICENSES.md)）。

截圖停在角落、標註用單鍵，這些操作是跟 [CleanShot X](https://cleanshot.com) 學的。它的功能多得多，需要雲端分享的話，去看看它。
