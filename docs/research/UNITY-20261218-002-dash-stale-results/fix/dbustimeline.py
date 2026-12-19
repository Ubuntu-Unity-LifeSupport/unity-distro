#!/usr/bin/env python3
# dbustimeline.py DBUS-LOG RETURN-EPOCH - UNITY-20261218-002 (from UNITY-20261215-004): from a stale.sh dbus-monitor log, the scope calls
# (OpenChannel, Search, Activate, SetViewType, CloseChannel) and their replies, with times relative to Return.
import re, sys
f = open(sys.argv[1]).read().split('\n'); ret = float(sys.argv[2]); calls = {}
for i, l in enumerate(f):
    m = re.match(r'(method call|method return|error) time=([\d.]+) sender=(\S+) -> destination=(\S+) serial=(\d+)(?: reply_serial=(\d+))?(?:.*member=(\w+))?', l)
    if not m: continue
    kind, t, s, d, ser, rser, mem = m.groups(); t = float(t)
    if kind == 'method call' and mem in ('Search', 'Activate', 'OpenChannel', 'SetViewType', 'CloseChannel'):
        calls[(s, ser)] = (t, mem)
        print(f"{t-ret:+8.3f} CALL {mem} {s}->{d} serial={ser} {' | '.join(x.strip() for x in f[i+1:i+3])[:90]}")
    elif kind in ('method return', 'error') and (d, rser) in calls:
        t0, mem = calls[(d, rser)]
        print(f"{t-ret:+8.3f} {kind.upper()} {mem} from {s} to {d} (call at {t0-ret:+.3f}, took {t-t0:.3f} s)")
