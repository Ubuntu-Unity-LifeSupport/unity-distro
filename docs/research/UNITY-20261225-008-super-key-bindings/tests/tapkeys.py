#!/usr/bin/python3
# tapkeys.py DRIVER.txt TRACE PICDIR TAG - builder: for each tap of tap.py, the time the Super key was held as the
# kernel saw it (press to release of evdev key 125 inside the cycle's window), any other key event in between, and
# whether the Dash opened (picture against the reference, as tapcount.sh). unity takes a release as a tap below 250 ms.
import re, subprocess, sys
drv, trace, pics, tag = sys.argv[1:5]
ev = [(int(m.group(1)), int(m.group(2)), int(m.group(3))) for m in (re.match(r'(\d+) KEY evdev (\d+) value (\d+)', l) for l in open(trace, errors='replace')) if m]
def opened(f):
    r = subprocess.run(['compare', '-metric', 'RMSE', '(', pics + '/' + tag + '-ref.png', '-crop', '500x300+80+60', ')', '(', f, '-crop', '500x300+80+60', ')', 'null:'], capture_output=True, text=True)
    return float(re.search(r'\((.*)\)', r.stderr).group(1)) > 0.05
k = {}; rows = []
for l in open(drv):
    m = re.match(r'cycle\s+(\d+) to TAP/(\S+) .* press between (\d+) \d+ and (\d+) \d+', l)
    if not m: continue
    d = m.group(2); k[d] = k.get(d, 0) + 1; t0, t1 = int(m.group(3)), int(m.group(4))
    w = [e for e in ev if t0 <= e[0] <= t1]
    dn = [e[0] for e in w if e[1] == 125 and e[2] == 1]; up = [e[0] for e in w if e[1] == 125 and e[2] == 0]
    other = sorted(set('%d/%d' % (e[1], e[2]) for e in w if e[1] != 125 or e[2] == 2))
    hold = (up[0] - dn[0]) / 1e6 if dn and up else -1
    o = opened('%s/%s-%s-%d.png' % (pics, tag, d, k[d]))
    rows.append((d, k[d], hold, o, other))
    print('tap %s number %2d: Super held %6.1f ms; Dash %s%s' % (d, k[d], hold, 'opened' if o else 'NOT opened', '; other key events in between: ' + ' '.join(other) if other else ''))
for d in sorted(k):
    r = [x for x in rows if x[0] == d]; h = sorted(x[2] for x in r)
    print('%s: asked %s s: held %.0f to %.0f ms (median %.0f); opened %d of %d; not opened with a hold under 250 ms: %s; not opened with 250 ms or more: %s; opened with 250 ms or more: %s' % (
        tag, d, h[0], h[-1], h[len(h) // 2], sum(x[3] for x in r), len(r),
        [(x[1], round(x[2])) for x in r if not x[3] and 0 <= x[2] < 250] or 'none', [(x[1], round(x[2])) for x in r if not x[3] and x[2] >= 250] or 'none', [(x[1], round(x[2])) for x in r if x[3] and x[2] >= 250] or 'none'))
