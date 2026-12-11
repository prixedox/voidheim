#!/usr/bin/env python3
# Loudness of each one-shot in a playtest mix (godot/playtest/pt_mix.gd): median and quietest loudest-100-ms
# RMS of its plays, and its peak, in dBFS. Usage: tools/playtest_loudness.py mix.wav mix.txt
import sys, wave, struct, math, statistics
w = wave.open(sys.argv[1]); sr = w.getframerate(); ch = w.getnchannels(); n = w.getnframes()
a = struct.unpack("<%dh" % (n * ch), w.readframes(n))
mono = [max(abs(a[i]), abs(a[i + 1])) / 32768 if ch == 2 else abs(a[i]) / 32768 for i in range(0, len(a), ch)]
marks = [l.split() for l in open(sys.argv[2]) if l.strip()]
db = lambda v: 20 * math.log10(v) if v > 1e-9 else -120
per = {}
win = int(0.1 * sr)
for k, (ms, name) in enumerate(marks):
    s = int(int(ms) / 1000 * sr); e = int(int(marks[k + 1][0]) / 1000 * sr) if k + 1 < len(marks) else len(mono)
    seg = mono[s:e]; best = 0
    for j in range(0, max(1, len(seg) - win), win // 2):
        r = math.sqrt(sum(x * x for x in seg[j:j + win]) / win); best = max(best, r)
    per.setdefault(name, []).append((db(best), db(max(seg, default=0))))
rows = sorted((statistics.median(v[0] for v in vs), min(v[0] for v in vs), max(v[1] for v in vs), name) for name, vs in per.items())
for r in rows: print("median %6.1f  min %6.1f  peak %6.1f  %s" % r)
