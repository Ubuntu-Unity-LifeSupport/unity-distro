#!/usr/bin/python3
# variants.py TAG REPS - test machine, as mike, session unlocked, the settings window open (UNITY-20261225-008), us
# layout: the other variants of the launcher's bindings that EnsureSuperKeybindings() creates, each REPS times at the
# script gaps 0.05 and 0.3 s after Super: Super, Shift+4 (a new instance of the application); Super, keypad 4 (NumLock
# off); Super, Shift + keypad 4; and Super, 5 (another icon of the launcher; opens its application once, which is
# closed at the end). One line per press with clock values for count.bt.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; reps = int(sys.argv[2])
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
print('%s unity %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout), flush=True)
kb.key('esc'); time.sleep(0.5); kb.key('down:super', 'sleep:0.5', '4', 'sleep:0.1', 'up:super'); time.sleep(6); print('windows: %s' % clients(), flush=True); i = 0
ROWS = [('shift-4', ['down:shift', '4', 'up:shift']), ('kp4', ['kp4']), ('shift-kp4', ['down:shift', 'kp4', 'up:shift']), ('5', ['5'])]
for r in range(reps):
    for name, toks in ROWS:
        for d in ('0.05', '0.3'):
            i += 1; time.sleep(1.0); t0 = now(); kb.key(*(['down:super', 'sleep:' + d] + toks + ['sleep:0.1', 'up:super'])); t1 = now(); time.sleep(2.5 if name == '5' else 1.5); w = clients()
            kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(0.3)
            print('cycle %3d to N4/%s-after-%s delay %s layout us press between %s and %s windows %d' % (i, name, d, d, t0, t1, len(w)), flush=True)
time.sleep(3); print('windows at the end: %s' % clients())
