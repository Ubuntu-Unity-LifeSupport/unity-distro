#!/usr/bin/python3
# stoptimes.py [UNIT] [SINCE] - on a test machine, read-only: how long the user unit took to stop, every time, from
# the journal ("Stopping ..." to "Stopped ..." or to a failure line), and how each stop ended (UNITY-20261223-002).
import json, subprocess, sys, collections
unit = sys.argv[1] if len(sys.argv) > 1 else 'indicator-sound.service'
since = sys.argv[2] if len(sys.argv) > 2 else '2026-12-01'
out = subprocess.run(['journalctl', '--no-pager', '-o', 'json', '--since', since, '_UID=1000', 'UNIT=' + unit, '+',
                      '_UID=1000', 'USER_UNIT=' + unit], capture_output=True, text=True).stdout
ev = []
for l in out.splitlines():
    try: d = json.loads(l)
    except ValueError: continue
    m = d.get('MESSAGE', '')
    if isinstance(m, list): continue
    ev.append((int(d['__REALTIME_TIMESTAMP']) / 1e6, d.get('_BOOT_ID', '')[:8], m))
ev.sort()
stops = []; start = None
for t, boot, m in ev:
    if m.startswith('Stopping '): start = (t, boot)
    elif start and start[1] == boot and (m.startswith('Stopped ') or 'Failed with result' in m or 'State \'stop-sigterm\' timed out' in m
                                         or 'Deactivated successfully' in m or 'Main process exited' in m):
        stops.append((t - start[0], m[:70], start[0], boot)); start = None
    elif start and start[1] != boot: stops.append((None, 'no end line in that boot', start[0], start[1])); start = None
if start: stops.append((None, 'no end line', start[0], start[1]))
known = [s for s in stops if s[0] is not None]
print('%s since %s: %d stops with an end line, %d without' % (unit, since, len(known), len(stops) - len(known)))
if known:
    ds = sorted(s[0] for s in known)
    print('  time to stop: min %.2f s, median %.2f s, max %.2f s; over 1 s: %d, over 5 s: %d, over 20 s: %d' % (
        ds[0], ds[len(ds) // 2], ds[-1], sum(d > 1 for d in ds), sum(d > 5 for d in ds), sum(d > 20 for d in ds)))
    ends = collections.Counter(s[1].split(' - ')[0][:60] for s in known)
    for k, n in ends.most_common(6): print('  %4d  %s' % (n, k))
    for s in sorted(known, reverse=True)[:5]:
        print('  slowest: %.2f s at epoch %.3f boot %s: %s' % (s[0], s[2], s[3], s[1]))
msgs = collections.Counter()
for t, boot, m in ev:
    if any(w in m for w in ('CRITICAL', 'assertion', 'WARNING', 'Name lost', 'core')): msgs[m[:110]] += 1
print('  messages of the unit naming a warning, a critical or an assertion:')
for k, n in msgs.most_common(8): print('  %4d  %s' % (n, k))
