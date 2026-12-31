#!/usr/bin/env python3
"""Play a lot of bot matches at once and add them up.

    python3 tools/balance.py [quick]

Run from the Godot project. Every row says how a role, a piece of furniture or a
number of players does against the average, which is all balance is.
"""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

JOBS = []
for bots in (2, 3, 4, 6, 8):
    for skill in (1, 2):
        JOBS.append(dict(bots=bots, skill=skill, mode="koth", map=["manor", "nursery", "cellars"][(bots + skill) % 3]))
JOBS += [dict(bots=b, skill=1, mode="fragments", map=m) for b, m in ((4, "manor"), (6, "nursery"))]
JOBS += [dict(bots=5, skill=s, mode="koth", map=m) for s, m in ((1, "cellars"), (2, "nursery"), (1, "manor"), (0, "manor"))]
if "quick" in sys.argv:
    JOBS = JOBS[::2]
MATCHES = os.environ.get("MATCHES", "3")

def run(j):
    env = dict(os.environ, SIM_JSON="1", SIM_MATCHES=MATCHES, SIM_BOTS=str(j["bots"]), SIM_SKILL=str(j["skill"]), SIM_MODE=j["mode"], SIM_MAP=j["map"])
    out = subprocess.run(["godot", "--headless", "--path", ".", "--fixed-fps", "60", "scenes/botsim.tscn"], env=env, capture_output=True, text=True, timeout=500).stdout
    line = [l for l in out.splitlines() if l.startswith("JSON ")]
    return json.loads(line[0][5:]) if line else None

with ThreadPoolExecutor(int(os.environ.get("CORES", "12"))) as pool:
    done = [r for r in pool.map(run, JOBS) if r]

def add(key, width):
    t = {}
    for r in done:
        for k, v in r[key].items():
            v = v if isinstance(v, list) else [v]
            t[k] = [a + b for a, b in zip(t.get(k, [0] * width), v + [0] * width)]
    return t

mean = lambda a: sum(a) / max(len(a), 1)
print(f"{sum(len(r['lengths']) for r in done)} matches, {sum(r['stuck'] for r in done)} stuck, "
      f"{100 * sum(r['blocks'] for r in done) / max(1, sum(r['hits'] + r['blocks'] for r in done)):.0f}% of attacks dodged\n")
print("players skill mode       match    each hold")
for r in sorted(done, key=lambda r: (r["mode"], r["skill"], r["bots"])):
    print(f"{r['bots']:4}   {r['skill']}     {r['mode']:9} {mean(r['lengths']):5.0f}s   {mean(r['holds']):5.1f}s")

g, d = add("ghosts", 3), add("role", 1)
allrate = sum(v[0] for v in d.values()) / sum(v[0] for v in g.values())
wins = sum(v[2] for v in g.values()) / sum(v[1] for v in g.values())
print("\nghost role    damage/min   vs average   wins vs average")
for k, v in sorted(g.items()):
    rate = d.get(k, [0])[0] / v[0]
    print(f"{k:12} {60 * rate:8.1f}   {100 * rate / allrate:7.0f}%   {100 * v[2] / v[1] / wins:9.0f}%   ({v[1]:.0f} players)")
b = add("bodies", 4)
hold = sum(v[0] for v in b.values()) / sum(v[1] for v in b.values())
print("\nbody role     each hold    vs average   wins vs average")
for k, v in sorted(b.items()):
    print(f"{k:12} {v[0] / max(v[1], 1):7.1f}s   {100 * v[0] / max(v[1], 1) / hold:7.0f}%   {100 * v[3] / max(v[2], 1) / wins:9.0f}%   ({v[2]:.0f} players)")
i, by = add("inside", 1), add("by", 1)
total = sum(v[0] for v in by.values())
print("\nwhat did it         share   per minute inside")
for k, v in sorted(by.items(), key=lambda kv: -kv[1][0]):
    t = i.get(k, [0])[0]
    print(f"{k:18} {100 * v[0] / total:5.1f}%   {60 * v[0] / t:6.1f}" if t else f"{k:18} {100 * v[0] / total:5.1f}%")
for k, v in sorted(i.items()):
    if k not in by:
        print(f"{k:18}   0.0%      0.0   ({v[0]:.0f}s inside)")
