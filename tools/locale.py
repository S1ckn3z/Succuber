"""Locales/*.lua aus tools/locale.txt erzeugen: Schlüssel¦Englisch¦Deutsch¦Spanisch¦Französisch¦Koreanisch. python -I tools/locale.py"""
import re, sys
L = ["enUS", "deDE", "esES", "frFR", "koKR"]; out = {l: [] for l in L}; bad = 0
for n, line in enumerate(open("tools/locale.txt", encoding="utf-8"), 1):
    p = line.rstrip("\n").split("¦")
    if len(p) != 6: print("Zeile", n, len(p), "Spalten:", line[:60]); bad = 1; continue
    spec = lambda s: sorted(re.findall(r"%(?:\d\$)?([ds])", s.replace("%%", "")))
    for l, s in zip(L, p[1:]):
        if spec(s) != spec(p[1]) or not s: print("Platzhalter", p[0], l); bad = 1
        out[l].append(f'\t{p[0]} = "' + s.replace("\\", "\\\\").replace('"', '\\"') + '",')
for l in L: open(f"Succuber/Locales/{l}.lua", "w", encoding="utf-8", newline="\n").write("-- Erzeugt von tools/locale.py aus tools/locale.txt, nicht von Hand ändern.\nlocal _, ns = ...\n\nns.Locale(\"" + l + "\", {\n" + "\n".join(out[l]) + "\n})\n")
print(len(out["enUS"]), "Texte"); sys.exit(bad)
