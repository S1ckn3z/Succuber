"""Generate our own sounds by calculation: horn, bell, cash register. python -I tools/sounds.py (needs ffmpeg)"""
import math, os, random, struct, subprocess, wave
R = 44100; random.seed(3)
def mix(n): return [0.0] * int(R * n)
def add(buf, at, dur, fn):
    o = int(at * R)
    for i in range(min(int(dur * R), len(buf) - o)): buf[o + i] += fn(i / R)
sin = lambda f, t: math.sin(2 * math.pi * f * t)
env = lambda t, d, a=.012, r=.05: min(1, t / a) * min(1, max(0, d - t) / r)
def horn():
    b = mix(.62)
    for at, d in ((0, .15), (.21, .36)):
        for f in (392, 494):   # two notes like an old taxi horn
            add(b, at, d, lambda t, f=f, d=d: env(t, d) * sum(sin(f * k, t) / k ** 1.25 for k in range(1, 9)) * .16)
    return b
def bell():
    b = mix(1.5)
    for at in (0, .17):
        for f, a, q in ((1480, .3, 4), (2960 * 1.01, .16, 6), (4440 * 1.02, .08, 9), (740, .08, 5)):
            add(b, at, 1.3, lambda t, f=f, a=a, q=q: a * math.exp(-q * t) * sin(f, t) * min(1, t / .002))
    return b
def till():
    b = mix(1.2)
    add(b, 0, .05, lambda t: random.uniform(-1, 1) * .3 * math.exp(-70 * t))
    add(b, .07, .05, lambda t: random.uniform(-1, 1) * .25 * math.exp(-60 * t))
    for f, a, q in ((2093, .28, 5), (2637, .2, 6), (5274, .07, 10)):
        add(b, .13, 1.0, lambda t, f=f, a=a, q=q: a * math.exp(-q * t) * sin(f, t) * min(1, t / .002))
    return b
for n, fn in (("horn", horn), ("bell", bell), ("till", till)):
    d = fn(); top = max(map(abs, d)); d = [v / top * .6 for v in d]
    w = wave.open(n + ".wav", "wb"); w.setparams((1, 2, R, 0, "NONE", "")); w.writeframes(b"".join(struct.pack("<h", int(v * 32767)) for v in d)); w.close()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", n + ".wav", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "4", f"Succuber/Sounds/{n}.ogg"], check=True); os.remove(n + ".wav")
