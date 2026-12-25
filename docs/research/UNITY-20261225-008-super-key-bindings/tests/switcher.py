#!/usr/bin/python3
# switcher.py TAG - test machine, as mike, session unlocked, the settings window open (UNITY-20261225-008), us layout:
# the launcher switcher and key repeat with Super held. For N = 1, 2, 4: Super down, Tab tapped N times, a screenshot
# TAG-tabN.png while Super is still held, Escape, Super up. Then three times: Super down, Tab held 1.2 s (key repeat),
# released, screenshot TAG-heldK.png while Super is held, Escape, Super up. Then "Super held while an icon comes back":
# the 4th favourite is taken out (one Super press after it), Super down, the favourites restored, 2 s, key 4, Super up,
# screenshot TAG-heldadd.png; then Super, 4 again, screenshot TAG-heldadd2.png. One line per step for count.bt.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; S = 'com.canonical.Unity.Launcher'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
print('%s unity %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout), flush=True)
kb.key('esc'); time.sleep(0.5); kb.key('down:super', 'sleep:0.5', '4', 'sleep:0.1', 'up:super'); time.sleep(6); print('windows: %s' % clients(), flush=True); i = 0
def step(what, toks, shot, after):
    global i
    i += 1; time.sleep(1.0); t0 = now(); kb.key(*toks); time.sleep(0.6); kb.shot('%s-%s' % (tag, shot)); kb.key(*after); t1 = now(); time.sleep(0.8); kb.key('esc'); time.sleep(0.4)
    print('cycle %3d to N4/%s delay 0.3 layout us press between %s and %s windows %s' % (i, what, t0, t1, clients()), flush=True)
for n in (1, 2, 4):
    step('tab-x%d' % n, ['down:super', 'sleep:0.3'] + ['tab', 'sleep:0.15'] * n, 'tab%d' % n, ['esc', 'sleep:0.3', 'up:super'])
for k in (1, 2, 3):
    step('tab-held-%d' % k, ['down:super', 'sleep:0.3', 'down:tab', 'sleep:1.2', 'up:tab'], 'held%d' % k, ['esc', 'sleep:0.3', 'up:super'])
F = gs('get', S, 'favorites'); fav = eval(F.replace('@as ', '')); apps = [f for f in fav if f.startswith('application://')]
gs('set', S, 'favorites', str([f for f in fav if f != apps[3]])); time.sleep(4); kb.key('down:super', 'sleep:0.4', 'up:super'); time.sleep(1); kb.key('esc'); time.sleep(0.5); kb.key('esc')
i += 1; time.sleep(1); t0 = now(); kb.key('down:super'); gs('set', S, 'favorites', F); time.sleep(2.5); kb.key('4', 'sleep:0.1', 'up:super'); t1 = now(); time.sleep(1.2); kb.shot('%s-heldadd' % tag); kb.key('esc'); time.sleep(0.5); kb.key('esc')
print('cycle %3d to N4/super-held-icon-restored delay 2.5 layout us press between %s and %s windows %s; favourites restored %s' % (i, t0, t1, clients(), gs('get', S, 'favorites') == F), flush=True)
step('after-restore', ['down:super', 'sleep:0.3', '4', 'sleep:0.1', 'up:super'], 'heldadd2', [])
print('windows at the end: %s' % clients())
