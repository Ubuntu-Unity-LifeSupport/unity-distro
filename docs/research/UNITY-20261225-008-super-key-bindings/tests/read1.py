#!/usr/bin/python3
# read1.py DRIVER.txt TRACE.txt - per cycle of row1.py: kernel gap Super to key, whether unity received the key,
# whether it was acted on (Dash activation for A, launcher handler for 4), and compiz's XUngrabKey / XGrabKey calls
# between the Super press and 0.6 s later: total, and for the key's own code with the time span without a grab.
import re, sys
tr = [(int(m.group(1)), m.group(2).strip()) for m in (re.match(r'(\d+) (.*)', l) for l in open(sys.argv[2], errors='replace')) if m]
K = {'A': (38, 30), 'N': (13, 5)}; res = {}; tot = []
for l in open(sys.argv[1]):
    m = re.match(r'cycle\s+(\d+) to (\S+) delay ([\d.]+) layout (\S+) press between (\d+) (\d+) and (\d+) (\d+)(.*)', l)
    if not m: continue
    a, b = int(m.group(5)), int(m.group(7)); ev = [(t, e) for t, e in tr if a <= t <= b + 600000000]
    xc, ec = K[m.group(2)[0]]
    sup = [t for t, e in ev if e == 'KEY evdev 125 value 1']; key = [t for t, e in ev if e == 'KEY evdev %d value 1' % ec]
    if not sup or not key: print('cycle', m.group(1), 'no kernel events'); continue
    s = sup[0]; got = any(e.startswith('EV press code %d ' % xc) for t, e in ev)
    done = any(e == 'CSA "a"' for t, e in ev) if xc == 38 else any(e == 'LAUNCHERKEY handled 1' for t, e in ev)
    ung = [(t, e) for t, e in ev if e.startswith('XUngrabKey')]; gr = [(t, e) for t, e in ev if e.startswith('XGrabKey')]
    ku = [t for t, e in ung if e.startswith('XUngrabKey %d ' % xc)]; kg = [t for t, e in gr if e.startswith('XGrabKey %d ' % xc)]
    ens = len([1 for t, e in ev if e == 'ENSURE enter'])
    win = ('own key: %d ungrab, %d grab calls, without a grab %.0f-%.0f ms after Super' % (len(ku), len(kg), (ku[0] - s) / 1e6, (kg[-1] - s) / 1e6)) if ku and kg else 'own key: %d ungrab, %d grab calls' % (len(ku), len(kg))
    res.setdefault(m.group(2), []).append((got, done)); tot.append((len(ung), len(gr)))
    print('cycle %2s %-18s gap %4.0f ms: %s, %s | bindings remade %d time(s); all keys: %d XUngrabKey, %d XGrabKey; %s' % (m.group(1), m.group(2), (key[0] - s) / 1e6, 'received' if got else 'NOT received', 'acted on' if done else 'not acted on', ens, len(ung), len(gr), win))
for k in sorted(res): print('%s: received %d of %d, acted on %d of %d' % (k, sum(g for g, d in res[k]), len(res[k]), sum(d for g, d in res[k]), len(res[k])))
if tot: print('per Super press, all keys: XUngrabKey %d to %d calls, XGrabKey %d to %d calls' % (min(u for u, g in tot), max(u for u, g in tot), min(g for u, g in tot), max(g for u, g in tot)))
