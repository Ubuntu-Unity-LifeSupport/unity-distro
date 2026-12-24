#!/usr/bin/python3
# recount.py PROBE... - recount probe files: a call is off the main thread when its thread id is not the manager's pid
import re, sys
tot = dict(sessions=0, closed=0, closed_off=0, inmain=0, inmain_off=0, end=0, end_off=0, nocall=0); offs = []
for f in sys.argv[1:]:
    try: head = open(f + '.head').read()
    except OSError: continue
    P = re.search(r'manager pid (\d+)', head); 
    if not P: continue
    P = P[1]; tot['sessions'] += 1; c = 0
    for l in open(f):
        m = re.match(r'\s*(.*)-(\d+)\s+\(\s*([\d-]+)\)\s+\[\d+\].*: (closed|inmain|end_phase):', l)
        if not m: continue
        off = m[2] != P
        if m[4] == 'closed': tot['closed'] += 1; tot['closed_off'] += off; c += 1
        elif m[4] == 'inmain': tot['inmain'] += 1; tot['inmain_off'] += off
        else: tot['end'] += 1; tot['end_off'] += off
        if off: offs.append('%s: %s by thread %s (%s), manager %s' % (f.split('/')[-1], m[4], m[2], m[1].strip(), P))
    tot['nocall'] += c == 0
print(tot); print('\n'.join(offs))
