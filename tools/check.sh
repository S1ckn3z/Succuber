#!/bin/sh
# Alle Prüfungen nebeneinander; Ergebnis 0 nur, wenn alles in Ordnung ist.
cd "$(dirname "$0")/.." || exit 1
LUA=${LUA:-.tools/lua5.1.exe}; out=$(mktemp -d); mkdir -p build/views; bad=0
luacheck=$(command -v luacheck || echo "$HOME/.cargo/bin/luacheck")
python -I tools/locale.py || bad=1 # zuerst, weil die Tests die Texte lesen
"$luacheck" Succuber -q >"$out/1" 2>&1 & p1=$!
"$LUA" tests/addon_test.lua >"$out/2" 2>&1 & p2=$!
sh tools/views.sh build/views >"$out/4" 2>&1 & p4=$!
for p in $p1 $p2 $p4; do wait "$p" || bad=1; done
cat "$out"/*; rm -r "$out"
[ $bad = 0 ] && echo "Alles in Ordnung" || echo "FEHLER"
exit $bad
