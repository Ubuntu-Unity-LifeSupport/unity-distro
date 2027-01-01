#!/usr/bin/python3
"""openq.py FILE - LightDM's log: stops with a question really open at the login screen (its process fails with "Failed during authentication" around the signal), and how many of them hung"""
import sys
runs, cur = [], []
for l in open(sys.argv[1], errors='replace'):
    if 'Logging to /var/log' in l and cur:
        runs.append(cur)
        cur = []
    cur.append(l.rstrip())
runs.append(cur)
stops = after = before = hung = 0
for r in runs:
    k = [i for i, l in enumerate(r) if 'Got signal 15' in l]
    if not k:
        continue
    k = k[0]
    stops += 1
    a = any('Failed during authentication' in l for l in r[k:])
    b = any('Failed during authentication' in l for l in r[max(0, k - 12):k])
    after += a
    before += b and not a
    hung += any('Started with service' in l for l in r[k:])
print('stops %d; with an open question %d: its process ended after the signal %d, before it %d; a new process after the signal (hang) %d' % (stops, after + before, after, before, hung))
