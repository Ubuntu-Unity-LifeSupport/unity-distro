#!/usr/bin/python3
# firstfork.py TRACE COMPIZ_PID - UNITY-20261212-022: one line per launch. GLib spawns through an intermediate child
# that forks the application and exits; the application pid is what GIO's "launched" signal reports. For each launch:
# when the application process appeared (since compiz's fork), its program, when it forked its first child (any), and
# when it forked its first long-lived descendant (alive at the end of the trace or living at least 1 s). A descendant
# forked before a scope move lands stays in unity7.service under U1.
import sys
from collections import defaultdict

trace, compiz = sys.argv[1], int(sys.argv[2])
children = defaultdict(list); execs = defaultdict(list); exits = defaultdict(list); spawns = []; tend = 0
for line in open(trace, errors="replace"):
    f = line.split()
    if len(f) < 4 or f[0] not in "FEX":
        continue
    t = int(f[1]) / 1e9; tend = max(tend, t)
    if f[0] == "F":
        children[int(f[2])].append((t, int(f[3])))
        if int(f[2]) == compiz:
            spawns.append((t, int(f[3])))
    elif f[0] == "E":
        execs[int(f[2])].append((t, f[3]))
    else:
        exits[int(f[2])].append(t)

def lived(c, t):
    after = [x for x in exits[c] if x >= t - 0.01]
    return (min(after) - t) if after else float('inf')

def name(p):
    return execs[p][-1][1].rsplit("/", 1)[-1] if execs[p] else "no exec"

def descendants(p, after=0.0):
    for t, c in children[p]:
        if t < after:
            continue
        yield t, c
        yield from descendants(c, t)

for t0, mid in spawns:
    if not children[mid]:
        print(f"spawn {mid}: no application child"); continue
    ta, app = sorted(children[mid])[0]
    kids = sorted((t, c) for t, c in children[app] if t >= ta)
    first = "%.1f ms (%s)" % ((kids[0][0] - ta) * 1000, name(kids[0][1])) if kids else "none"
    longl = sorted((t, c) for t, c in descendants(app, ta) if t >= ta and lived(c, t) >= 1.0)
    fl = "%.1f ms (%s)" % ((longl[0][0] - ta) * 1000, name(longl[0][1])) if longl else "none"
    print(f"app {name(app):14s} pid {app}: +{(ta - t0) * 1000:.1f} ms after compiz's fork; first child {first}; "
          f"first long-lived descendant {fl}")
