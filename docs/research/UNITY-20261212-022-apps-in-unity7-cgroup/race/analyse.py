#!/usr/bin/python3
# analyse.py TRACE COMPIZ_PID - UNITY-20261212-022: for each process compiz forked (one per launch), print its execs and
# every descendant process with the time since the spawn, and whether it was still alive at the end of the trace.
# A descendant forked before the time a scope move would land stays in unity7.service under U1.
import sys
from collections import defaultdict

trace, compiz = sys.argv[1], int(sys.argv[2])
children = defaultdict(list)   # pid -> [(t, child)]
execs = defaultdict(list)      # pid -> [(t, file)]
exits = {}
spawns = []
for line in open(trace, errors="replace"):
    f = line.split()
    if not f or f[0] not in "FEX" or len(f) < 4:
        continue
    t = int(f[1]) / 1e9
    if f[0] == "F":
        parent, child = int(f[2]), int(f[3])
        children[parent].append((t, child))
        if parent == compiz:
            spawns.append((t, child))
    elif f[0] == "E":
        execs[int(f[2])].append((t, f[3]))
    elif f[0] == "X":
        exits[int(f[2])] = t

def walk(pid, t0, depth, out):
    for t, c in sorted(children[pid]):
        name = execs[c][-1][1].rsplit("/", 1)[-1] if execs[c] else "(no exec)"
        alive = "exited %.3f s" % (exits[c] - t0) if c in exits else "ALIVE at end"
        out.append((t - t0, depth, c, name, alive))
        walk(c, t0, depth + 1, out)

for t0, pid in spawns:
    first = execs[pid][0][1] if execs[pid] else "(no exec)"
    last = execs[pid][-1][1].rsplit("/", 1)[-1] if execs[pid] else "-"
    st = "exited %.3f s" % (exits[pid] - t0) if pid in exits else "ALIVE at end"
    print(f"== spawn pid {pid} at {t0:.3f}: exec {first} -> {last}; {st}; execs at "
          + ", ".join("+%.1f ms" % ((t - t0) * 1000) for t, _ in execs[pid]))
    out = []
    walk(pid, t0, 1, out)
    for dt, depth, c, name, alive in out:
        print(f"   {'  ' * (depth - 1)}+{dt * 1000:8.1f} ms  pid {c} {name}  ({alive})")
    if not out:
        print("   (no descendants)")
