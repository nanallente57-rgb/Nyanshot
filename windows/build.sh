#!/bin/zsh
# 在 Mac 上先看看 Windows 版編不編得過：用 CrossOver 裡附的 C# 編譯器，不用另外下載。公開的 exe 是在 Windows 上用 build.ps1 編的
# zsh build.sh            → build/Nyanshot.exe
# SELFTEST=1 zsh build.sh → build/NyanshotTest.exe
# 用到的測試環境叫 nyanshot-test（CrossOver 的 Bottle），沒有會自己開一個；不碰別的 Bottle
set -euo pipefail
cd "${0:A:h}"; C=/Applications/CrossOver.app/Contents/SharedSupport/CrossOver; M=($C/share/wine/mono/wine-mono-*(N[1])); B=nyanshot-test; export WINEDEBUG=-all
[[ -d ~/Library/Application\ Support/CrossOver/Bottles/$B ]] || $C/bin/cxbottle --bottle $B --create --template win10_64 >/dev/null
wine() { $C/bin/wine --bottle $B "$@" 2> >(grep -vE "^(\+|wine|MoltenVK|\[mvk)" >&2); }
w() { print -r -- "Z:${1//\//\\}"; }
A=$M/lib/mono/4.8-api; R=(-nostdlib -noconfig); for n in mscorlib System System.Core System.Drawing System.Windows.Forms System.Web.Extensions; do R+=("-r:$(w $A/$n.dll)"); done
for n in PresentationCore PresentationFramework WindowsBase System.Xaml UIAutomationTypes UIAutomationProvider; do f=($M/lib/mono/gac/$n/*/$n.dll(N[1])); R+=("-r:$(w $f)"); done
mkdir -p build; S=(*.cs); [[ -n ${SELFTEST:-} ]] && S+=(../tests/SelfTest.cs)
wine "$(w $M/lib/mono/4.5/csc.exe)" -nologo -utf8output -langversion:7.3 -deterministic -unsafe $R -target:winexe -optimize -out:build/Nyanshot${SELFTEST:+Test}.exe ${SELFTEST:+-define:SELFTEST} -win32icon:../icon/Nyanshot.ico -win32manifest:app.manifest -resource:../Resources/words.json,words.json -resource:words.json,words.win.json -resource:../icon/Nyanshot.ico,icon.ico $S && ls -la build/Nyanshot${SELFTEST:+Test}.exe
