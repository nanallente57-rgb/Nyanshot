#!/bin/zsh
# zsh build.sh            → build.noindex/Nyanshot.app
# zsh build.sh --install  → 再裝到 /Applications（要先結束 Nyanshot）
# SELFTEST=1 zsh build.sh → 測試版（build.test.noindex），會自己操作自己；識別碼和暫存資料夾都和正式版分開，正式版不含這段
# App 開了沙盒，而且沒有網路權限：系統會擋掉所有連線
set -euo pipefail
cd "${0:A:h}"; ROOT=$PWD; NAME=Nyanshot; ID=$(plutil -extract CFBundleIdentifier raw Resources/Info.plist)
SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk; [[ -d $SDK ]] || SDK=$(xcrun --sdk macosx --show-sdk-path)
OUT=$ROOT/build${SELFTEST:+.test}.noindex; APP=$OUT/$NAME.app; TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT; mkdir -p "$OUT"
cp Resources/Info.plist Resources/$NAME.entitlements "$TMP/"
SRC=("$ROOT"/Sources/*.swift "$ROOT"/Sources/macshot/*.swift); OPT=(-O)
if [[ -n ${SELFTEST:-} ]]; then
  SRC+=("$ROOT"/tests/*.swift); OPT=(-O -g -D SELFTEST)
  plutil -replace CFBundleIdentifier -string $ID.test "$TMP/Info.plist"; sed -i '' "s|/Library/Caches/$ID/|/Library/Caches/$ID.test/|" "$TMP/$NAME.entitlements"
fi
# 在暫存資料夾裡編，零碎檔才不會掉在專案裡；檔案路徑換成短的，成品裡不會有這台電腦的資料夾名稱
(cd "$TMP" && swiftc $OPT -wmo -swift-version 5 -sdk "$SDK" -target arm64-apple-macos26.0 -parse-as-library -module-name $NAME -file-prefix-map "$ROOT=." $SRC -o $NAME)
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$TMP/$NAME" "$APP/Contents/MacOS/"; cp "$TMP/Info.plist" "$APP/Contents/"; cp -R Resources/AppIcon.icns Resources/words.json Resources/*.lproj "$APP/Contents/Resources/"; cp LICENSE "$APP/Contents/Resources/LICENSE.txt"
[[ -n ${SELFTEST:-} ]] || strip -x "$APP/Contents/MacOS/$NAME"; xattr -cr "$APP"
SIGN=(--force --options runtime --timestamp=none --entitlements "$TMP/$NAME.entitlements")
ID=-; [[ -s .signing ]] && ID=$(<.signing)   # 憑證的名字放在 .signing；沒有就用臨時簽名
codesign $SIGN --sign "$ID" "$APP"
codesign --verify --strict "$APP"; echo "好了：$APP（$(du -sh "$APP" | cut -f1 | tr -d ' ')）"
if [[ ${1:-} == --install && -z ${SELFTEST:-} ]]; then
  pgrep -xq $NAME && { echo "$NAME 還開著，先結束它"; exit 1; }
  [[ -e /Applications/$NAME.app ]] && mv /Applications/$NAME.app "$TMP/old.app"
  ditto "$APP" /Applications/$NAME.app; echo "裝好了：/Applications/$NAME.app"
fi
