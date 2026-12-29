<img src="docs/images/icon.png" width="96" alt="">

# Nyanshot

English | [Traditional Chinese](README.zh-TW.md) | [Simplified Chinese](README.zh-CN.md) | [Japanese](README.ja.md)

A screenshot and screen recording app for Mac and Windows. Each capture waits in the corner of the screen in a cat-shaped frame. You can drag it straight into a chat, click it to annotate, or pin it on top of your other windows.

![Selecting a photo, an orange cat frame appearing in the corner, then dragging it into a chat](docs/images/en/demo.gif)

<sub>The cat frame, selection and buttons are the app's own. The desktop and chat behind them are drawn. The pictures on this page show the Mac version.</sub>

The Mac version requires macOS 26 or later and Apple silicon, and is a 1.5 MB download. The Windows version requires Windows 10 (version 2004 or later) or 11, and is a single 0.5 MB file. Both are free.

I think a screenshot app is fine with just screenshots, so I left out OCR, translation and cloud uploads. If you need the text in a picture, my other app [Caterpret](https://github.com/nanallente57-rgb/Caterpret) reads formulas and translates what's on your screen. You can run both; the shortcuts don't clash.

## Install

### Mac

Download `Nyanshot.zip` from the [latest release](../../releases/latest), unzip it and move Nyanshot to Applications.

macOS will block it the first time you open it. Go to System Settings › Privacy & Security and click Open Anyway ([Apple's instructions](https://support.apple.com/102445)).

It then asks you to turn on Nyanshot under Screen & System Audio Recording, and restarts itself once you have.

### Windows

Download `Nyanshot.exe` from the [latest release](../../releases/latest), put it anywhere and open it. There is nothing to install. If Windows shows a warning, click More info, then Run anyway.

The cat is at the right end of the taskbar. If you don't see it, click the arrow there.

## Usage

| Mac | Windows | |
|---|---|---|
| ⌃⌘A | Ctrl+Alt+A | Drag to capture an area. Space switches to picking a window, Esc cancels |
| ⌃⌘Z | Ctrl+Alt+Z | Set up the frame first, then choose a screenshot, scrolling capture, timer or recording. Starts from the last area you used |
| ⌃⌘P | Ctrl+Alt+P | Pin the image or text on your clipboard to the screen |

With the second one, the frame stays put while you adjust it, and the options are underneath:

![A framed photo with buttons below it: Full Screen, Window, Scrolling, Timer, Record, the size, and Capture](docs/images/en/bar.png)

Everything else is in the menu under the cat, and you can give any of it a shortcut in Settings. Nyanshot takes these key combinations for itself while it's open, so another app using the same ones won't respond.

To capture an open menu or a playing video, turn on Freeze the screen in Settings. The screen then holds still when you press the shortcut. On Windows it always does.

### The cat in the corner

Captures wait in the corner of the screen, in a frame that follows the shape of the picture. There are six cats, and they take turns.

![Six cat frames: orange, white, calico, black, grey and siamese, holding a photo, a chart, a map, a night view, a chat and a recipe](docs/images/cats.png)

Hover for copy, save, annotate and pin, or click an empty part of the picture to annotate it. To get rid of it, click the ×, or on a Mac swipe it toward the screen edge with two fingers. If you didn't mean to, the menu can bring it back. Saved files go to the Desktop unless you pick another folder in Settings.

### Pinning

Pin a capture, frame and all, to keep it above your other windows. The third shortcut does the same with an image or text on your clipboard.

![Four things pinned over a document: a clear map, a faded photo, a note with a dinner booking, and a black cat's head](docs/images/en/pins.png)

Drag an edge to resize. The paw prints at the top right control opacity, and fewer paws means fainter. Clicking the cat's head collapses the image to just the head, and clicking it again opens it.

### Annotating

![The annotation window, with an arrow, an oval, numbers, text and a pixelated area on a map](docs/images/en/edit.png)

Every tool has a single-key shortcut: `V` select, `K` crop, `R` rectangle, `F` filled rectangle, `E` oval, `A` arrow, `L` line, `T` text, `P` pixelate, `C` number, `D` pen, `M` highlighter. `` ` `` and `+` change the thickness, and ⌘C or Ctrl+C copies the whole image and closes the window.

### Scrolling capture

![On the left, the scrolling part of a page in a frame. On the right, the finished long image](docs/images/en/long.png)

Frame the part that scrolls, then scroll down. If you go too fast the pieces can't be matched, and it will ask you to scroll back a little.

Auto-Scroll can scroll to the end for you. It scrolls while the pointer is inside the frame, pauses when you move it out, and stops when you press Esc. What it has captured so far is kept.

On a Mac, Auto-Scroll controls another app, so it needs your permission in System Settings. The first time you click it, it shows you how:

- **All apps.** You set it up once, but this lets Nyanshot control your whole Mac.
- **Only apps you choose.** Add Safari, for example, and Nyanshot can't control anything else. You'll see this option if your version of macOS supports it.

If you scroll yourself, it needs neither. Windows doesn't ask for any permission.

### Recording

![The recording buttons: microphone, system audio, pointer, clicks, GIF and Record](docs/images/en/record.png)

Saves a video or a GIF, with or without the microphone and system audio. Videos can be trimmed afterward or converted to a GIF.

### Languages

The interface is in English, Traditional Chinese, Simplified Chinese and Japanese, and follows your system language unless you change it.

## Privacy

Nyanshot doesn't go online and doesn't keep a usage log. The Mac version is also sandboxed, without the network permission.

Captures you haven't saved get deleted after a day.

| | Mac | Windows |
|---|---|---|
| Unsaved captures | `~/Library/Caches/app.nyanshot.Nyanshot` | `%LOCALAPPDATA%\Nyanshot` |
| Settings | `~/Library/Containers/app.nyanshot.Nyanshot` | `%APPDATA%\Nyanshot` |

To uninstall, turn off opening at login, then delete the app and those two folders.

macOS only asks about the microphone if you turn it on for a recording. Permission to control other apps is only used by Auto-Scroll, and only requested when you click it.

## Not fully tested

I only have one display, so multiple displays are untested. So is Auto-Scroll with only the apps you choose. I use macOS 27 and have not tried it on macOS 26 yet.

The Windows version was tested on my Windows 11 PC and on GitHub's Windows Server 2022 and 2025 machines. I have not tried it on Windows 10 yet.

Please open an [issue](../../issues) if something breaks.

## Building

```bash
zsh build.sh
```

You need the Xcode Command Line Tools. The Windows version, the tests and a list of the source files are in [docs/building.md](docs/building.md).

## License

[GPL-3.0](LICENSE), because scroll stitching and GIF encoding in the Mac version use code from [macshot](https://github.com/sw33tLie/macshot) ([details](THIRD_PARTY_LICENSES.md)).

The thumbnail in the corner and the single-key tools are borrowed from [CleanShot X](https://cleanshot.com). It does a lot more, so take a look at it if you need cloud sharing.
