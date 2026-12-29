<img src="docs/images/icon.png" width="96" alt="">

# Nyanshot

[English](README.md) | [Traditional Chinese](README.zh-TW.md) | Simplified Chinese | [Japanese](README.ja.md)

Mac 和 Windows 的截图、录屏软件。截完的图会装进一个猫猫框，停在屏幕角落。可以直接拖进聊天窗口、点开标注，或者钉在屏幕上对照。

![框选一张照片，左下角出现橘猫框，再把它拖进聊天窗口](docs/images/zh-Hans/demo.gif)

<sub>猫猫框、选取框和按钮都是软件真正的画面，后面的桌面和聊天窗口是画的。这一页的图都是 Mac 版。</sub>

Mac 版需要 macOS 26 以上和 Apple 芯片，下载 1.5 MB。Windows 版需要 Windows 10（2004 以后）或 11，是一个 0.5 MB 的文件。都是免费的。

我觉得截图软件把截图做好就够了，所以没有做 OCR、翻译和云端。想识别图里的文字，可以用我的另一个软件 [Caterpret](https://github.com/nanallente57-rgb/Caterpret)，它能识别公式，也能翻译屏幕上的文字。两个同时开着，快捷键不冲突。

## 安装

### Mac

下载[最新版](../../releases/latest)的 `Nyanshot.zip`，解压后把 Nyanshot 拖到“应用程序”。

第一次打开会被 macOS 拦下来，到“系统设置 › 隐私与安全性”点“仍要打开”就行（[苹果的说明](https://support.apple.com/zh-cn/102445)）。

然后它会请你在“录屏与系统录音”里打开 Nyanshot。打开之后它会自己重启。

### Windows

下载[最新版](../../releases/latest)的 `Nyanshot.exe`，放在哪里都行，直接打开，不用安装。Windows 如果弹出警告，点“更多信息”，再点“仍要运行”。

猫在任务栏右边，看不到的话点那里的箭头。

## 使用

| Mac | Windows | |
|---|---|---|
| ⌃⌘A | Ctrl+Alt+A | 拖动选一块区域。按空格键改成选窗口，按 Esc 取消 |
| ⌃⌘Z | Ctrl+Alt+Z | 先把框调好，再选截图、长截图、倒计时还是录屏。会记住上次框的位置 |
| ⌃⌘P | Ctrl+Alt+P | 把剪贴板里的图片或文字钉在屏幕上 |

用第二组的话，框会留在屏幕上慢慢调，下面有一排按钮：

![框好的照片，下面一排按钮：全屏、窗口、长截图、倒计时、录屏、尺寸、截图](docs/images/zh-Hans/bar.png)

其他功能在小猫里（Mac 在菜单栏，Windows 在任务栏），也都能在设置里指定快捷键。Nyanshot 开着的时候会独占这几组按键，别的软件如果用了同一组就没反应。

要截打开的菜单或正在播的视频，先在设置里打开“定住画面”，按下快捷键时画面就会停住。Windows 版一定会停住，不用设置。

### 角落的猫猫框

截完的图会停在屏幕角落，框的形状跟着图的比例走。猫有六种，轮流出现。

![六个猫猫框：橘猫、白猫、三花、黑猫、灰猫、暹罗，里面是照片、图表、地图、夜景、对话和菜谱](docs/images/cats.png)

鼠标移上去有拷贝、存储、标注和钉图，点图片的空白处就会打开标注。不要的点叉叉，Mac 也可以用两指往屏幕边缘划掉。收错了可以从小猫的菜单找回来。图默认存到桌面，可以在设置里换。

### 钉在屏幕上

要对照的图可以连框一起钉在最上面。剪贴板里的图片和文字也可以，按第三组快捷键。

![文档上钉着四样东西：清楚的地图、调淡的照片、一张写着订位时间的便条、一颗收起来的黑猫头](docs/images/zh-Hans/pins.png)

拉边缘可以缩放，右上角那排猫脚印是调透明度的，脚印越少越淡。点猫头会收成一颗头，再点一次就打开。

### 标注

![标注窗口：地图上有箭头、圆圈、编号、文字和马赛克](docs/images/zh-Hans/edit.png)

工具都有单键：`V` 选择、`K` 裁剪、`R` 方框、`F` 实心方框、`E` 圆圈、`A` 箭头、`L` 直线、`T` 文字、`P` 马赛克、`C` 编号、`D` 画笔、`M` 荧光笔。`` ` `` 和 `+` 调粗细，⌘C（Windows 是 Ctrl+C）拷贝整张并关闭。

### 长截图

![左边框住网页会滚动的部分，右边是接好的长图](docs/images/zh-Hans/long.png)

框住会滚动的部分，然后往下滚。滚太快会接不上，这时它会提醒你往回滚一点。

也可以点“自动滚”让它替你滚到底。鼠标在框里才会滚，移出去就暂停，按 esc 停下，已经接好的会留着。

在 Mac 上，自动滚要控制别的 App，所以得先在系统设置给它权限，第一次点的时候会告诉你怎么给：

- **允许所有 App**：加一次就好，但这等于让它控制整台 Mac。
- **只允许你挑的 App**：例如只加 Safari，其他 App 它动不了。你的 macOS 有这个功能才会出现这个选项。

自己滚的话，都不用给。Windows 没有这种权限，点了就会滚。

### 录屏

![录屏的按钮：麦克风、系统声音、鼠标、点击圈、GIF、录屏](docs/images/zh-Hans/record.png)

可以录成视频或 GIF，麦克风和系统声音录不录都能选。视频录完可以剪头尾，也可以再转成 GIF。

### 语言

界面有简体中文、繁体中文、英文和日文，默认跟随系统。

## 隐私

Nyanshot 不联网，也不写使用记录。Mac 版在沙盒里运行，连网络权限都没有。

还没保存的截图和录屏，超过一天就删掉。

| | Mac | Windows |
|---|---|---|
| 还没保存的 | `~/Library/Caches/app.nyanshot.Nyanshot` | `%LOCALAPPDATA%\Nyanshot` |
| 设置 | `~/Library/Containers/app.nyanshot.Nyanshot` | `%APPDATA%\Nyanshot` |

不想用了，先关掉登录时打开的设置，再把软件和这两个文件夹删掉。

麦克风要等你在录屏时打开它才会问。控制其他 App 的权限只有“自动滚”会用到，点了才会问。

## 还没测完的

我只有一个屏幕，所以多个屏幕没测过。自动滚“只允许你挑的 App”也还没实际用过。我用的是 macOS 27，macOS 26 还没试过。

Windows 版在我的 Windows 11 电脑，还有 GitHub 的 Windows Server 2022、2025 上测过，Windows 10 还没试过。

遇到问题请提 [issue](../../issues)。

## 编译

```bash
zsh build.sh
```

需要 Xcode Command Line Tools。Windows 版、测试和文件说明在 [docs/building.md](docs/building.md)（英文）。

## 许可证

[GPL-3.0](LICENSE)，因为 Mac 版的长截图拼接和 GIF 用了 [macshot](https://github.com/sw33tLie/macshot) 的代码（[详细](THIRD_PARTY_LICENSES.md)）。

截图停在角落、标注用单键，这些操作是跟 [CleanShot X](https://cleanshot.com) 学的。它的功能多得多，需要云端分享的话，去看看它。
