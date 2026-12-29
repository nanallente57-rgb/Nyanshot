#!/bin/zsh
# 在 GitHub 的 Mac 上跑測試：zsh tests/ci.sh <放結果的資料夾> <一組測試>…
cd "${0:A:h}/.."; O=$1; shift; mkdir -p $O; sw_vers | tee $O/system.txt
for g in $@; do
  echo "== $g"; NYANSHOT_TEST=$g perl -e 'alarm 110; exec @ARGV' ./build.test.noindex/Nyanshot.app/Contents/MacOS/Nyanshot 2>&1 | grep -v '^20' | tee $O/${g%%,*}.txt
done
cp ~/Library/Caches/app.nyanshot.Nyanshot.test/test/*.png $O/ 2>/dev/null; true
