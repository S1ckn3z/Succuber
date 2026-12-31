"""Every game function and frame method in use must occur in the Forever UI sources.
python -I tools/apicheck.py <.../wow-ui-source-forever/Interface/AddOns>"""
import glob,os,re,sys
# In the game, but not used by Blizzard's own Lua code; SuccuberMeter is ours. wowlua-ls checks these globals.
KNOWN={"ERR_TRADE_COMPLETE","GetGuildRosterInfo","JoinChannelByName","JoinTemporaryChannel","PlaySoundFile","SuccuberMeter"}
src=[]
for r,_,fs in os.walk(sys.argv[1]):
    for f in fs:
        if f.endswith((".lua",".xml")): src.append(open(os.path.join(r,f),encoding="utf-8",errors="replace").read())
allsrc="\n".join(src); words=set(re.findall(r"[A-Za-z_]\w+",allsrc)); print(len(src),"source files")
code="\n".join(open(f,encoding="utf-8").read() for f in glob.glob("Succuber/**/*.lua",recursive=True))
code=re.sub(r"--[^\n]*","",code)
glo=re.findall(r'"(\w+)"',re.search(r"read_globals = \{(.*?)\n\}",open(".luacheckrc",encoding="utf-8").read(),re.S)[1])
ns=set(re.findall(r"\b(C_\w+|Settings)\.(\w+)",code)); own=set(re.findall(r"function \w+[:.](\w+)",code))
meth=set(re.findall(r":([A-Z]\w+)\(",code))-own
ev=set(re.findall(r'ns\.On\("(\w+)"',code))
miss=[g for g in glo if g not in words and g not in KNOWN]+[a+"."+b for a,b in ns if b not in words]+[":"+m for m in meth if m not in words]+[e for e in ev if e not in words]
print("checked:",len(glo),"globals,",len(ns),"namespaced,",len(meth),"methods,",len(ev),"events"); print("not found:",miss or "nothing")
doc="\n".join(open(f,encoding="utf-8").read() for f in glob.glob(sys.argv[1]+"/Blizzard_APIDocumentationGenerated/*.lua"))
for n in sorted({b for _,b in ns}|meth|set(glo)):
    m=re.search(r'Name = "%s",\s*Type = "Function",(.*?)(?:Arguments|Returns|\n\t\t\})'%n,doc,re.S)
    if m and re.search(r"HasRestrictions|IsProtected|Hardware|RequiresNon",m[1]): print("restricted:",n," ".join(m[1].split())[:150])
sys.exit(bool(miss))
