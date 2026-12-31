"""Build and check the CurseForge package. python tools/release.py"""
import re, sys, zipfile
from pathlib import Path
A = Path("Succuber"); toc = (A / "Succuber.toc").read_text(encoding="utf-8")
ver = re.search(r"## Version: (\S+)", toc)[1]
if f'ns.VERSION = "{ver}"' not in (A / "Core.lua").read_text(encoding="utf-8"): sys.exit("Version differs between Core.lua and .toc")
if f"## {ver}" not in Path("CHANGELOG.md").read_text(encoding="utf-8"): sys.exit("Version missing in CHANGELOG")
# Dev.lua and the log are for development only and never go into the package.
toc = toc.replace(", SuccuberLog", "").replace("Dev.lua\n", "")
files = sorted(f for f in A.rglob("*") if f.is_file() and f.name != "Dev.lua")
listed = {l.strip().replace("\\", "/") for l in toc.splitlines() if l.strip() and not l.startswith("#")}
lua = {f.relative_to(A).as_posix() for f in files if f.suffix == ".lua"}
if listed != lua: sys.exit(f".toc and files do not match: {listed ^ lua}")
for f in files:
    if f.suffix not in {".lua", ".toc", ".tga", ".ogg", ".ttf", ".txt"}: sys.exit(f"Unexpected file: {f}")
    b = f.read_bytes()
    if f.suffix in {".lua", ".toc"} and (b.startswith(b"\xef\xbb\xbf") or b"\r" in b): sys.exit(f"BOM or CRLF: {f}")
Path("dist").mkdir(exist_ok=True); out = Path(f"dist/Succuber-{ver}.zip")
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for name, data in [(f.as_posix(), toc.encode() if f.suffix == ".toc" else f.read_bytes()) for f in files] + [("Succuber/LICENSE.txt", Path("LICENSE").read_bytes())]:
        i = zipfile.ZipInfo(name, (2026, 12, 31, 12, 0, 0)); i.external_attr = 0x81B60000; i.compress_type = zipfile.ZIP_DEFLATED; z.writestr(i, data)
with zipfile.ZipFile(out) as z: assert z.testzip() is None; assert not any(b"SuccuberLog" in z.read(n) or n.endswith("Dev.lua") for n in z.namelist()), "development parts in the package"; print(out, len(z.namelist()), "files", out.stat().st_size // 1024, "KB")
