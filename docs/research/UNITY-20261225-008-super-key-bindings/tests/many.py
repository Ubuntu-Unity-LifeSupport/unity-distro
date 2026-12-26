#!/usr/bin/python3
# many.py TAG N - test machine, as mike, session unlocked, the settings window open (UNITY-20261225-008), us layout:
# N presses of "Super, key 0.05 s later", alternating the lens key A and the launcher's 4, 0.5 s apart; Escape after
# each. One line per press with clock values for count.bt.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; n = int(sys.argv[2])
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
print('%s unity %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout), flush=True)
kb.key('esc'); time.sleep(0.5); kb.key('down:super', 'sleep:0.5', '4', 'sleep:0.1', 'up:super'); time.sleep(6); print('windows: %s' % clients(), flush=True)
for i in range(n):
    key = 'a' if i % 2 == 0 else '4'; time.sleep(0.3); t0 = now(); kb.key('down:super', 'sleep:0.05', key, 'sleep:0.05', 'up:super'); t1 = now(); time.sleep(0.5)
    kb.key('esc'); time.sleep(0.25); kb.key('esc')
    print('cycle %3d to %s delay 0.05 layout us press between %s and %s' % (i + 1, ('A' if key == 'a' else 'N4') + '/many', t0, t1), flush=True)
print('windows at the end: %s; compiz RSS kB %s' % (clients(), subprocess.run('ps -o rss= -p $(pidof compiz)', shell=True, capture_output=True, text=True).stdout.strip()))
