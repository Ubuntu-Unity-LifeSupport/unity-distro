#!/usr/bin/python3
# matrix.py TAG [REPEATS] - test machine, as mike, session unlocked, no application windows open (UNITY-20261223-014):
# Unity's shortcuts with the us and with the ru layout active, each row REPEATS times (default 2), 2.5 s apart.
# Keys by position on a uinput keyboard (keyd.py). Observed without pictures: is the Dash or HUD window viewable, which
# window is active, which new client window appeared. A screenshot is kept for every row as ~/p14/TAG-LAYOUT-ROW-N.png.
import os, subprocess, sys, time
sys.path.insert(0, '/home/mike/p14'); import kb
tag = sys.argv[1]; reps = int(sys.argv[2]) if len(sys.argv) > 2 else 2
def ids():
    o = subprocess.run(['xwininfo', '-root', '-tree'], capture_output=True, text=True, errors='replace').stdout
    r = {}
    for l in o.splitlines():
        for n in ('unity-dash', 'Hud'):
            if '"%s"' % n in l: r[n] = l.split()[0]
    return r
ID = ids()
def viewable(n):
    o = subprocess.run(['xwininfo', '-id', ID[n]], capture_output=True, text=True).stdout
    return 'IsViewable' in o
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
def to(l):
    for i in range(3):
        if kb.group()[1] == l: return True
        kb.key('super+space'); time.sleep(1)
    return kb.group()[1] == l
ROWS = [  # name, keys, wait, what to close with
 ('super tap (Dash)', ['super'], 1.5, ['esc']),
 ('super+a (applications lens)', ['down:super', 'sleep:0.3', 'a', 'sleep:0.1', 'up:super'], 1.5, ['esc']),
 ('super+f (files lens)', ['down:super', 'sleep:0.3', 'f', 'sleep:0.1', 'up:super'], 1.5, ['esc']),
 ('super+m (music lens)', ['down:super', 'sleep:0.3', 'm', 'sleep:0.1', 'up:super'], 1.5, ['esc']),
 ('super+1 (first launcher icon)', ['down:super', 'sleep:0.7', '1', 'sleep:0.1', 'up:super'], 7, ['ctrl+q']),
 ('super+4 (fourth launcher icon)', ['down:super', 'sleep:0.7', '4', 'sleep:0.1', 'up:super'], 5, ['alt+f4']),
]
if len(sys.argv) > 3: ROWS = [r for r in ROWS if any(k in r[0] for k in sys.argv[3].split(','))]
for lay in ('us', 'ru'):
    for name, keys, wait, close in ROWS:
        for r in range(reps):
            if not to(lay): print('STOP layout'); sys.exit(1)
            time.sleep(2.5); kb.shot('%s-ref' % tag) if not os.path.exists('/home/mike/p14/%s-ref.png' % tag) else None; c0 = clients()
            kb.key(*keys); time.sleep(wait)
            d, h, c1 = viewable('unity-dash'), viewable('Hud'), clients()
            new = [w for w in c1 if w not in c0]
            f = '%s-%s-%s-%d' % (tag, lay, name.split(' (')[0].replace('+', '_').replace(' ', '_'), r + 1); kb.shot(f)
            print('%s | %-30s | run %d | Dash %-3s | HUD %-3s | new window: %s' % (lay, name, r + 1, 'yes' if d else 'no', 'yes' if h else 'no', new or '-'), flush=True)
            kb.key(*close); time.sleep(1.2)
            if viewable('unity-dash') or viewable('Hud'): kb.key('esc'); time.sleep(0.8)
to('us')
for p in subprocess.run(['pidof', 'soffice.bin', 'gnome-terminal-server'], capture_output=True, text=True).stdout.split(): os.kill(int(p), 15)
