#!/bin/zsh
# zsh make.sh [候選/乙.html] → ../Resources/AppIcon.icns、icon.png 和 Windows 用的 Nyanshot.ico（不給檔名就用 icon.html）
set -euo pipefail
cd "${0:A:h}"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; I=$T/AppIcon.iconset; mkdir $I
swiftc -o $T/shoot shoot.swift; $T/shoot ${1:-icon.html} $T; cp $T/icon.png icon.png
for n in 16 32 128 256 512; do sips -z $n $n icon.png --out $I/icon_${n}x${n}.png >/dev/null; sips -z $((n*2)) $((n*2)) icon.png --out $I/icon_${n}x${n}@2x.png >/dev/null; done
iconutil -c icns $I -o ../Resources/AppIcon.icns
swiftc -o $T/ico ico.swift; $T/ico
