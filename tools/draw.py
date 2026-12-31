"""Listen aus tests/draw.lua zu Bildern zeichnen und Textbreiten prüfen.
python tools/draw.py <ordner> widths   schreibt die Buchstabenbreiten der Schrift
python tools/draw.py <ordner> [sprache] zeichnet die Listen (doppelte Auflösung)"""
import glob, os, re, sys
from PIL import Image, ImageChops, ImageDraw, ImageFont
Z = 2
D = sys.argv[1]
FILES = ["Succuber/Fonts/SairaCondensed-SemiBold.ttf", "Succuber/Fonts/SairaCondensed-ExtraBold.ttf"]
KO = ["C:/Windows/Fonts/malgun.ttf", "C:/Windows/Fonts/malgunbd.ttf"]
ONLY = sys.argv[2] if len(sys.argv) > 2 else ""
if ONLY == "widths":
    chars = [chr(c) for c in list(range(32, 127)) + list(range(160, 383)) + [0x2013, 0x2026, 0xD7]]
    with open(D + "/widths.lua", "w", encoding="utf-8", newline="\n") as o:
        o.write("return {")
        for f in FILES:
            q = ImageFont.truetype(f, 1000)
            o.write("{" + ",".join("[%s]=%.3f" % ('"\\%d"' % ord(c) if c in '"\\' else '"%s"' % c, q.getlength(c) / 1000) for c in chars) + "},")
        o.write("}")
    sys.exit()
fonts, tex = {}, {}
def font(size, bold, t):
    ko = bool(re.search("[\u1100-\u11ff\u3130-\u318f\uac00-\ud7a3]", t))
    k = (size, bold, ko)
    if k not in fonts: fonts[k] = ImageFont.truetype((KO if ko else FILES)[bold], round(size * Z))
    return fonts[k]
def coin(size, kind):
    c = {"Gold": ((240, 190, 60), (150, 95, 15)), "Silver": ((205, 210, 215), (110, 115, 125)), "Copper": ((205, 125, 75), (115, 55, 25))}[kind]
    im = Image.new("RGBA", (64, 64)); d = ImageDraw.Draw(im)
    d.ellipse((6, 6, 58, 58), fill=c[1]); d.ellipse((9, 8, 54, 53), fill=c[0]); d.ellipse((19, 18, 44, 43), outline=c[1], width=4)
    return im.resize((size, size), Image.LANCZOS)
def width(t, q, h):
    n = 0
    for z in re.split(r"(\|T.*?\|t|\|c[0-9a-fA-F]{8}|\|r)", t):
        n += h if z.startswith("|T") else 0 if z == "|r" or re.match(r"\|c[0-9a-fA-F]{8}$", z) else q.getlength(z)
    return n
def lines(t, q, h, w, wrap):
    for part in t.split("\\n"):
        if not wrap: yield part; continue
        cur = ""
        for word in part.split(" "):
            if cur and width(cur + " " + word, q, h) > w: yield cur; cur = word
            else: cur = (cur + " " + word) if cur else word
        yield cur
bad = 0
for f in sorted(glob.glob(D + "/" + ONLY + "*.txt")):
    rows = [l.rstrip("\n").split("\t") for l in open(f, encoding="utf-8")]
    im = Image.new("RGBA", (1920 * Z, 1080 * Z)); warn = []; roots = []
    for p in rows:
        x, y, w, h = [float(v) * Z for v in p[1:5]]
        if p[0] == "root": roots.append((x, y, x + w, y + h)); continue
        a = max(0, min(1, float(p[5]))); box = (round(x), round(y), round(x + w), round(y + h))
        if box[2] <= box[0] or box[3] <= box[1]: continue
        if p[0] == "fill":
            im.alpha_composite(Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), tuple(round(float(v) * 255) for v in p[6:9]) + (round(a * 255),)), box[:2])
        elif p[0] == "img":
            if p[6] not in tex: tex[p[6]] = Image.open("Succuber/Art/" + p[6]).convert("RGBA")
            t = tex[p[6]]; l, rr, tt, bb = [float(v) for v in p[11:15]]
            if (l, rr, tt, bb) != (0, 1, 0, 1): t = t.crop((round(l * t.width), round(tt * t.height), round(rr * t.width), round(bb * t.height)))
            size = (box[2] - box[0], box[3] - box[1])
            if p[7] == "1":
                t2 = t.resize((t.width * Z, t.height * Z)); o = Image.new("RGBA", size)
                for i in range(0, size[0], t2.width):
                    for j in range(0, size[1], t2.height): o.paste(t2, (i, j))
            else: o = t.resize(size, Image.LANCZOS)
            r, g, b, k = o.split(); tint = [float(v) for v in p[8:11]]
            o = Image.merge("RGBA", [c.point(lambda v, m=m: round(v * m)) for c, m in zip((r, g, b), tint)] + [k.point(lambda v: round(v * a))])
            im.alpha_composite(o, box[:2])
        else:
            t, fixed = p[15], p[14] == "1"
            if not t: continue
            size = float(p[6]); q = font(size, int(p[7]), t); em = size * Z
            ls = list(lines(t, q, em, w, p[9] == "1")); step = em * 1.18
            if fixed and max(width(l, q, em) for l in ls) * (1.0 if p[9] == "1" else 1.03) > w + 1 or fixed and len(ls) > 1 and len(ls) * step > h + 4: warn.append("%s (%d > %d)" % (t, max(width(l, q, em) for l in ls) / Z, w / Z))
            base = tuple(round(float(v) * 255) for v in p[11:14])
            top = y if p[10] == "1" else y + h / 2 - len(ls) * step / 2
            o = Image.new("RGBA", im.size) if a < 1 else im; d = ImageDraw.Draw(o)
            for i, l in enumerate(ls):
                n = width(l, q, em); sx = {"LEFT": x, "RIGHT": x + w - n, "CENTER": x + w / 2 - n / 2}[p[8]]; mid = top + (i + .5) * step; col = base
                for z in re.split(r"(\|T.*?\|t|\|c[0-9a-fA-F]{8}|\|r)", l):
                    if z.startswith("|T"):
                        s = round(em * .8); o.alpha_composite(coin(s, re.search("UI-(.*?)Icon", z).group(1)), (round(sx + em * .1), round(mid - s / 2))); sx += em
                    elif z == "|r": col = base
                    elif re.match(r"\|c[0-9a-fA-F]{8}$", z): col = tuple(int(z[k:k + 2], 16) for k in (4, 6, 8))
                    elif z: d.text((sx, mid), z, font=q, fill=col, anchor="lm"); sx += q.getlength(z)
            if a < 1: o.putalpha(o.getchannel("A").point(lambda v: round(v * a))); im.alpha_composite(o)
    x0, y0, x1, y1 = [round(g(r[i] for r in roots)) for i, g in ((0, min), (1, min), (2, max), (3, max))]
    im.crop((x0, y0, x1, y1)).save(f[:-3] + "png")
    bad += len(warn)
    if warn: print(os.path.basename(f), "ZU BREIT:", *warn, sep="\n   ")
print(bad, "Texte zu breit")
sys.exit(bad > 0)
