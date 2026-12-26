#!/usr/bin/python3
# keys.py DRIVER.txt TRACE.txt CODE... - per cycle: compiz's XUngrabKey / XGrabKey calls for the given X key codes
# (with Super, mask 0x40 only) from the Super press to 0.8 s after the cycle, which key presses unity received, and
# whether the Dash's activation or the launcher's handler acted.
import re, sys
tr = [(int(m.group(1)), m.group(2).strip()) for m in (re.match(r'(\d+) (.*)', l) for l in open(sys.argv[2], errors='replace')) if m]
codes = sys.argv[3:]
for l in open(sys.argv[1]):
    m = re.match(r'cycle\s+(\d+) to (\S+) delay ([\d.]+) layout (\S+) press between (\d+) (\d+) and (\d+) (\d+)(.*)', l)
    if not m: continue
    a, b = int(m.group(5)), int(m.group(7)); ev = [e for t, e in tr if a <= t <= b + 800000000]
    parts = []
    for c in codes:
        u = len([1 for e in ev if e == 'XUngrabKey %s mods 0x40' % c]); g = len([1 for e in ev if e == 'XGrabKey %s mods 0x40' % c])
        parts.append('key %s: %d ungrab, %d grab' % (c, u, g))
    got = [e.split()[3] for e in ev if e.startswith('EV press code') and 'state 0x40' in e]
    act = [e for e in ev if e.startswith('CSA') or e == 'LAUNCHERKEY handled 1']
    print('cycle %s %-24s layout %-6s | %s | all keys: %d ungrab, %d grab | with Super unity received key codes %s | %s' % (m.group(1), m.group(2), m.group(4), '; '.join(parts), len([1 for e in ev if e.startswith('XUngrabKey')]), len([1 for e in ev if e.startswith('XGrabKey')]), ','.join(got) or 'none', '; '.join(act) or 'no action'))
