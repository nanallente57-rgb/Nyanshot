# Building Nyanshot

A native Mac app in Swift. Nothing is downloaded.

```bash
zsh build.sh
```

The app ends up in `build.noindex`. Add `--install` to put it in `/Applications`; quit Nyanshot first. You need the Xcode Command Line Tools. The build is signed ad hoc, and macOS then asks for the screen recording permission again after every build. To avoid that, put the name of a certificate of your own in a file called `.signing`.

## Words

The interface text is in `Resources/words.json`: Traditional Chinese, Simplified Chinese, English, Japanese, in this order. What macOS shows when it asks for a permission is in `Resources/*.lproj`. To check that nothing is missing or left over:

```bash
python3 tests/words.py
```

## Tests

The test build operates itself. It takes over the screen while it runs, so run one group at a time; each stops after 90 seconds at most. It has its own identifier, settings and cache, and never touches the app you use. Pictures and results go to `~/Library/Caches/app.nyanshot.Nyanshot.test/test/`.

```bash
SELFTEST=1 zsh build.sh
```

```bash
NYANSHOT_TEST=area,options,misc ./build.test.noindex/Nyanshot.app/Contents/MacOS/Nyanshot
```

The groups are `area`, `bars`, `edit`, `scroll`, `auto`, `real`, `allow`, `record`, `misc`, `more`, `options`, `ratio`, `lost`, `pins`, `pinui`, `paws`, `tap`, `tidy`, `asks`, `again`, `click`, `cat`, `menu`, `press`, `cold`, `looks` and `words`. `options` needs `area` before it. `real` sends real scrolling and key presses, so whatever starts it needs permission to control the Mac. `looks` draws the settings and the bars in all four languages without showing them; `words` changes the language while windows are open. The release build contains none of this.

Every push also queues the tests on GitHub's Macs with macOS 26 (`.github/workflows/macos.yml`), `real` included. If no machine is free within 15 minutes, GitHub cancels them. The results and screenshots are kept in `refs/ci/0` to `refs/ci/4`:

```bash
git fetch origin 'refs/ci/*:refs/ci/*'
```

The pictures in the READMEs come from the test build too. It draws the app's own windows on a drawn desktop without putting anything on screen (`tests/Pictures.swift`), and `docs/tools/pictures.py` (needs Pillow) turns the result into `docs/images`:

```bash
ONLY=en FILM=1 NYANSHOT_TEST=pictures ./build.test.noindex/Nyanshot.app/Contents/MacOS/Nyanshot
```

```bash
python3 docs/tools/pictures.py ~/Library/Caches/app.nyanshot.Nyanshot.test/test/pictures en
```

## Where things are

| | |
|---|---|
| `Picker.swift` | Choosing an area, and the bar below it |
| `Shelf.swift`, `Note.swift` | The thumbnail in the corner; the shape of the note, the six cats and their faces |
| `Pin.swift` | Pinned pictures, and reading the clipboard |
| `Editor.swift`, `Canvas.swift`, `Mark.swift` | Annotation; the keys are in `Tool.key` |
| `Recorder.swift`, `Trimmer.swift` | Recording, GIFs and trimming |
| `Scroller.swift`, `Access.swift` | Scrolling capture; asking for permission to auto-scroll |
| `Safety.swift` | Puts back a click that never arrived. It compares counts in memory and writes nothing |
| `Item.swift` | One capture and its file, and clearing out old ones |
| `Settings.swift`, `Words.swift` | Settings, and looking up text |
| `App.swift` | The menu, and what happens after a capture |
| `Icons.swift`, `CatIcon.swift` | The icons in the menu and the bar, all drawn in code |
| `macshot/` | Stitching and the GIF encoder, from [macshot](https://github.com/sw33tLie/macshot) (GPL-3.0) |

The app icon is made from `icon/`: `python3 gen.py icon.html j0 && zsh make.sh`.
