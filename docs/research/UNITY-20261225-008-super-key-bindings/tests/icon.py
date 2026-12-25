#!/usr/bin/python3
# icon.py TAG - test machine, as mike, session unlocked (UNITY-20261225-008): the set of launcher shortcuts changes.
# The settings window is open and focused. Steps, each "Super, key 4 after 0.3 s" unless said:
#   1 with the icon set as it is; 2 after the 4th favourite was taken out of the launcher's favourites (the running
#   settings icon then moves; which icon is number 4 is printed from the favourites); 3 again; 4 a Super tap alone
#   (does the Dash open); 5 Super, 4, released quickly (does the digit cancel the tap); then the favourites are put
#   back; 6 after that; 7 again. A screenshot TAG-N.png 1.2 s after each press.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; S = 'com.canonical.Unity.Launcher'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
F = gs('get', S, 'favorites'); fav = eval(F.replace('@as ', '')); apps = [f for f in fav if f.startswith('application://')]
print('%s unity %s; favourites: %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout, fav), flush=True)
kb.key('esc'); time.sleep(0.5); kb.key('down:super', 'sleep:0.5', '4', 'sleep:0.1', 'up:super'); time.sleep(6); print('windows: %s' % clients(), flush=True); i = 0
def press(what, toks):
    global i
    i += 1; time.sleep(1.0); t0 = now(); kb.key(*toks); t1 = now(); time.sleep(1.2); kb.shot('%s-%d' % (tag, i)); w = clients()
    kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(0.3)
    print('cycle %3d to N4/%s delay 0.3 layout us press between %s and %s windows %s' % (i, what, t0, t1, w), flush=True)
P = ['down:super', 'sleep:0.3', '4', 'sleep:0.1', 'up:super']
press('as-it-is', P)
short = [f for f in fav if f != apps[3]]; gs('set', S, 'favorites', str(short)); time.sleep(4); print('favourites now: %s' % gs('get', S, 'favorites'), flush=True)
press('icon-4-removed', P); press('icon-4-removed-again', P)
press('super-tap-alone', ['down:super', 'sleep:0.08', 'up:super']); press('super-4-quick', ['down:super', 'sleep:0.05', '4', 'up:super'])
gs('set', S, 'favorites', F); time.sleep(4); print('favourites restored: %s' % (gs('get', S, 'favorites') == F), flush=True)
press('icons-back', P); press('icons-back-again', P)
print('windows at the end: %s' % clients())
