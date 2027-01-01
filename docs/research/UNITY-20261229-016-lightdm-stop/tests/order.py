#!/usr/bin/python3
"""order.py FILE - for each run of LightDM in its log: what came first when it was stopped at the login screen"""
import re
import sys
runs, cur = [], []
for l in open(sys.argv[1], errors='replace'):
    if 'Logging to /var/log' in l and cur:
        runs.append(cur)
        cur = []
    cur.append(l.rstrip())
runs.append(cur)
n = {}
for r in runs:
    k = [i for i, l in enumerate(r) if 'Got signal 15' in l]
    if not k:
        n['not stopped by a signal'] = n.get('not stopped by a signal', 0) + 1
        continue
    k = k[0]
    asked = any('Prompt greeter with' in l for l in r[:k])
    before = any('Authentication stopped before completion' in l for l in r[max(0, k - 12):k])
    late = [l for l in r[k:] if 'Greeter start authentication' in l]
    started = [l for l in r[k:] if 'Started with service' in l]
    key = 'question open %s | password process ended BEFORE our signal %s | asked again after it %s | new process %s' % (
        'yes' if asked else 'no', 'yes' if before else 'no', 'yes' if late else 'no', 'YES' if started else 'no')
    n[key] = n.get(key, 0) + 1
for k in sorted(n):
    print('%4d  %s' % (n[k], k))
