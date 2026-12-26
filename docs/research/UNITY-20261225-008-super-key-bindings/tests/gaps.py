#!/usr/bin/python3
# gaps.py DRIVER.txt TRACE.txt KEYCODE_X EVDEV - per cycle: the kernel's gap between the Super press and the key's
# press (ms), whether unity received the key (X key code KEYCODE_X), and compiz's ungrab/re-grab of key 38 if traced.
import re, sys
tr = [(int(m.group(1)), m.group(2).strip()) for m in (re.match(r'(\d+) (.*)', l) for l in open(sys.argv[2], errors='replace')) if m]
X = {'A': (38, 30), 'T': (28, 20)}
res = {}
for l in open(sys.argv[1]):
    m = re.match(r'cycle\s+(\d+) to (\S+) delay ([\d.]+) layout (\S+) press between (\d+) (\d+) and (\d+) (\d+)(.*)', l)
    if not m: continue
    a, b = int(m.group(5)), int(m.group(7)); ev = [(t, e) for t, e in tr if a <= t <= b + 400000000]
    k = m.group(2)[0]; xc, ec = X.get(k, (38, 30))
    sup = [t for t, e in ev if e == 'KEY evdev 125 value 1']; key = [t for t, e in ev if e == 'KEY evdev %d value 1' % ec]
    got = [t for t, e in ev if e.startswith('EV press code %d ' % xc)]
    ung = [t for t, e in ev if e.startswith('XUngrabKey 38')]; gr = [t for t, e in ev if e.startswith('XGrabKey 38')]
    if not sup or not key: print('cycle', m.group(1), 'no kernel events found'); continue
    gap = (key[0] - sup[0]) / 1e6
    win = ('key 38 without a grab from %.0f to %.0f ms after Super' % ((ung[0] - sup[0]) / 1e6, (gr[-1] - sup[0]) / 1e6)) if ung and gr else ''
    res.setdefault(m.group(2), []).append((gap, bool(got)))
    print('cycle %2s %-22s kernel gap Super to key %4.0f ms: %s  %s%s' % (m.group(1), m.group(2), gap, 'received by unity' if got else 'NOT received', win, m.group(9)))
for k in sorted(res):
    h = [g for g, ok in res[k] if ok]; mi = [g for g, ok in res[k] if not ok]
    print('%s: received %d (gaps %s ms), missed %d (gaps %s ms)' % (k, len(h), ' '.join('%.0f' % g for g in sorted(h)), len(mi), ' '.join('%.0f' % g for g in sorted(mi))))
