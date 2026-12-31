"""Protokoll der Entwicklerfassung lesen (nach /suclog, /reload oder Ausloggen).
python tools/log.py [Muster] [-s N]   Muster: regulärer Ausdruck, z. B. "FEHLER|SPERRE"; -s 1 ist die vorletzte Sitzung
Spielordner bei Bedarf in der Umgebungsvariable WOW_FOREVER angeben."""
import os, re, sys, time
from pathlib import Path
sys.stdout.reconfigure(encoding="utf-8")
W = Path(os.environ.get("WOW_FOREVER", "C:/Program Files (x86)/World of Warcraft/_forever_")) / "WTF/Account"
a = sys.argv[1:]; back = 0
if "-s" in a: i = a.index("-s"); back = int(a[i + 1]); del a[i:i + 2]
files = sorted(W.glob("*/SavedVariables/Succuber.lua"), key=lambda f: f.stat().st_mtime)
if not files: sys.exit("Keine gespeicherte Datei gefunden")
f = files[-1]; t = f.read_text(encoding="utf-8", errors="replace")
if "SuccuberLog" not in t: sys.exit(f"Noch kein Protokoll in der Datei (Stand {time.ctime(f.stat().st_mtime)})")
part = t[t.index("SuccuberLog"):]
unq = lambda s: re.sub(r"\\(.)", r"\1", s)
sessions, cur = [], None
for l in part.splitlines():
    l = l.strip()
    if re.match(r'\["lines"\]', l): 
        if sessions and sessions[-1][0] and not sessions[-1][1]: cur = sessions[-1][1]
        else: cur = []; sessions.append([None, cur])
    elif m := re.match(r'\["at"\] = "(.*)"', l):
        if sessions and sessions[-1][0] is None: sessions[-1][0] = m[1]
        else: sessions.append([m[1], cur := []])
    elif (m := re.match(r'(?:\[\d+\] = )?"(.*)",?(?: -- \[\d+\])?$', l)) and cur is not None: cur.append(unq(m[1]))
sessions = [s for s in sessions if s[1]]
at, lines = sessions[-1 - back]
print(f"# Sitzung {at}, {len(lines)} Zeilen, {len(sessions)} Sitzungen, gespeichert {time.ctime(f.stat().st_mtime)}")
for l in lines:
    if not a or re.search(a[0], l): print(l)
