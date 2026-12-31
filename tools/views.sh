#!/bin/sh
# Alle Ansichten in allen Sprachen zeichnen, je Sprache nebeneinander. Aufruf: tools/views.sh <ordner>
cd "$(dirname "$0")/.." || exit 1
export PYTHONIOENCODING=utf-8
python tools/draw.py "$1" widths || exit 1
bad=0; ps=
for l in enUS deDE esES frFR koKR; do ( .tools/lua5.1.exe tests/draw.lua "$1" $l && python tools/draw.py "$1" $l ) & ps="$ps $!"; done
for p in $ps; do wait "$p" || bad=1; done
exit $bad
