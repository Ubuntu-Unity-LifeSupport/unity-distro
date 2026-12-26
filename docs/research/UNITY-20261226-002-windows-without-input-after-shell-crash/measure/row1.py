#!/usr/bin/python3
# row1.py TAG REPS [first] - test machine, as mike, session unlocked (UNITY-20261225-008), us layout, no layout switch.
# The settings window (launcher icon 4) is opened once and stays; then REPS times for each of the keys A (lens) and 4
# (launcher: focuses the running settings, opens no window) and each script gap 0.02, 0.05, 0.15, 0.3 s:
# Super down, the key, Super up. One line per press with clock values for count.bt.
# With "first": no preparation at all; the very first key event of the script is the Super of cycle 1 (first Super
# press of a session), key A at 0.05.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; reps = int(sys.argv[2]); first = len(sys.argv) > 3
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
print('%s unity %s; layout %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout, subprocess.run('setxkbmap -query | grep layout', shell=True, capture_output=True, text=True).stdout.split()[-1]), flush=True)
i = 0
def press(key, d):
    global i
    i += 1; time.sleep(0.8); t0 = now(); kb.key('down:super', 'sleep:' + d, key, 'sleep:0.1', 'up:super'); t1 = now(); time.sleep(1.2)
    kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(0.3)
    print('cycle %3d to %s delay %s layout us press between %s and %s windows %d' % (i, ('A' if key == 'a' else 'N4') + '/key-after-' + d, d, t0, t1, len(clients())), flush=True)
if first:
    press('a', '0.05')
else:
    kb.key('esc'); time.sleep(0.5); kb.key('down:super', 'sleep:0.5', '4', 'sleep:0.1', 'up:super'); time.sleep(6); print('windows after opening settings: %s' % clients(), flush=True)
for r in range(reps):
    for key in ('a', '4'):
        for d in ('0.02', '0.05', '0.15', '0.3'):
            press(key, d)
print('windows at the end: %s' % clients())
