"""Data/Places.lua aus den Spieldaten erzeugen (CSV-Export der DB2-Tabellen, z. B. wago.tools).
python -I tools/places.py <ordner mit csv>   Dateien: UiMap, UiMapAssignment, TaxiNodes, Map, dazu <Tabelle>.<sprache>.csv"""
import csv, sys, re
D = sys.argv[1]; LOC = ["deDE", "esES", "frFR", "koKR"]
rd = lambda n: list(csv.DictReader(open(f"{D}/{n}.csv", encoding="utf-8")))
names = {(t, l): {r["ID"]: r[c] for r in rd(f"{t}.{l}")} for t, c in (("UiMap", "Name_lang"), ("TaxiNodes", "Name_lang"), ("Map", "MapName_lang")) for l in LOC}
maps = {r["ID"]: r for r in rd("UiMap")}
assign = [a for a in rd("UiMapAssignment") if maps.get(a["UiMapID"], {}).get("Type") == "3" and a["UiMapID"] not in ("2521", "2665")]
CITY = {"1453", "1454", "1455", "1456", "1457", "1458"}
def pos(cont, wx, wy, want=None):
    """Welt -> kleinste Zonenkarte, die den Punkt enthält."""
    best = None
    for a in assign:
        if a["MapID"] != cont or a["UiMapID"] in CITY or want and a["UiMapID"] != want: continue
        x0, y0, x1, y1 = (float(a[f"Region_{i}"]) for i in (0, 1, 3, 4))
        if x0 <= wx <= x1 and y0 <= wy <= y1:
            size = (x1 - x0) * (y1 - y0)
            if not best or size < best[0]: best = (size, a["UiMapID"], (y1 - wy) / (y1 - y0), (x1 - wx) / (x1 - x0))
    return best and best[1:]
out, seen = [], set()
def add(kind, en, m, x, y, side, loc):
    pid = re.sub(r"[^a-z0-9]", "", en.lower())
    if pid in seen: return
    seen.add(pid)
    q = lambda s: '"' + s.replace('"', '\\"') + '"'
    n = ", ".join(f"{l} = {q(v)}" for l, v in loc.items() if v and v != en)
    out.append(f'\t{{ id = "{pid}", kind = "{kind}", en = {q(en)}, map = {m}, x = {x:.3f}, y = {y:.3f}' + (f', side = "{side}"' if side else "") + (f", n = {{ {n} }}" if n else "") + " },")
sides = {"1453": "A", "1455": "A", "1457": "A", "1454": "H", "1456": "H", "1458": "H"}
for m in sorted(CITY): add("city", maps[m]["Name_lang"].replace(" City", ""), m, .5, .5, sides[m], {l: names["UiMap", l][m] for l in LOC})
first = lambda s: re.split(r"[,，(]| - ", s)[0].strip()
# Zonenkarten überlappen: bei Flugpunkten sagt der Name die Zone, bei Eingängen diese Liste (Karten-ID der Instanz -> Zone)
def zone(name):
    z = name.split(",")[-1].strip()
    return next((m for m, r in maps.items() if r["Type"] == "3" and m not in CITY and r["Name_lang"].startswith(z) or r["Name_lang"].endswith(z) and len(z) > 6), None)
DOOR = {"189": "1420", "33": "1421", "230": "1428", "229": "1428", "409": "1428", "469": "1428", "289": "1422", "329": "1423", "389": "1454",
        "43": "1413", "47": "1413", "129": "1413", "48": "1440", "209": "1446", "249": "1445"}
towns = {}
SKIP = re.compile(r"^(Quest|Transport|Generic|zz|Programmer|Fishing|Southshore Ferry|Naxxramas|Dun Baldar|Frostwolf|Eastern Plaguelands|Moonglade$|.* Tower)|Northshire")
CITYN = ("Stormwind", "Ironforge", "Undercity", "Thunder Bluff", "Orgrimmar")
for r in rd("TaxiNodes"):
    n = first(r["Name_lang"]); f = int(r["Flags"]) & 3
    if SKIP.search(r["Name_lang"]) or n in CITYN: continue
    t = towns.setdefault(n, dict(r=r, f=0)); t["f"] |= f or 3
for n, t in sorted(towns.items()):
    r = t["r"]; p = pos(r["ContinentID"], float(r["Pos_0"]), float(r["Pos_1"]), zone(r["Name_lang"])) or pos(r["ContinentID"], float(r["Pos_0"]), float(r["Pos_1"]))
    if not p: print("ohne Karte:", n); continue
    add("town", n, *p, {1: "A", 2: "H"}.get(t["f"]), {l: first(names["TaxiNodes", l][r["ID"]]) for l in LOC})
for r in rd("Map"):
    if r["InstanceType"] not in "12" or float(r["Corpse_0"]) == 0 or r["MapName_lang"].startswith("<") or r["ID"] in ("34",): continue
    p = pos(r["CorpseMapID"], float(r["Corpse_0"]), float(r["Corpse_1"]), DOOR.get(r["ID"])) or r["ID"] in DOOR and (DOOR[r["ID"]], .5, .5)
    if p: add("dungeon", r["MapName_lang"], *p, "H" if r["ID"] == "389" else None, {l: names["Map", l][r["ID"]] for l in LOC})
for m, r in sorted(maps.items(), key=lambda k: k[1]["Name_lang"]):
    if r["Type"] == "3" and m not in CITY and m not in ("2521", "2665"): add("zone", r["Name_lang"], m, .5, .5, None, {l: names["UiMap", l][m] for l in LOC})
open("Succuber/Data/Places.lua", "w", encoding="utf-8", newline="\n").write("-- Erzeugt von tools/places.py aus den Spieldaten 1.60.1, nicht von Hand ändern.\nlocal _, ns = ...\n\nns.PlaceData = {\n" + "\n".join(out) + "\n}\n")
print(len(out), "Orte")
