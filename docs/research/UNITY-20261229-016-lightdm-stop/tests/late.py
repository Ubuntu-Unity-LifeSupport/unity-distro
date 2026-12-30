#!/usr/bin/python3
"""late.py FILE [SINCE_RUN] - LightDM's log: for each stop, how many questions came after "Stopping", how many new processes, and whether it says "Stopped" """
import sys
runs, cur = [], []
for l in open(sys.argv[1], errors='replace'):
    if 'Logging to /var/log' in l and cur:
        runs.append(cur)
        cur = []
    cur.append(l.rstrip())
runs.append(cur)
t = lambda l: float(l[l.index('+') + 1:l.index('s]')]) if l.startswith('[+') else None
i = 0
for r in runs[int(sys.argv[2]) if len(sys.argv) > 2 else 0:]:
    k = [n for n, l in enumerate(r) if 'Got signal 15' in l]
    if not k:
        continue
    i += 1
    a = r[k[0]:]
    times = [t(l) for l in a if t(l) is not None]
    print('stop %d: late questions %d, new processes after them %d, seat says stopped %s, last line %.2f s after the signal' % (
        i, sum('Greeter start authentication' in l for l in a), sum('Started with service' in l for l in a), 'yes' if any('Seat seat0: Stopped' in l for l in a) else 'NO', times[-1] - times[0]))
