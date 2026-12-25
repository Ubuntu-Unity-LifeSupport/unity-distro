#!/usr/bin/python3
# lockrow.py TAG - test machine, as mike, session unlocked, settings window open or not (UNITY-20261225-008):
# two presses before the lock (Super, A after 0.3 s; Super, 4 after 0.3 s); lock with Super+L and wait for LockedHint;
# while locked: Super, A and Super, 4; the password is typed (again once if still locked); 6 s; a screenshot
# TAG-unlocked.png (is a Dash or anything open in the session); then the first press after the unlock: Super, A after
# 0.05 s, and Super, A / Super, 4 after 0.3 s. One line per press with clock values for count.bt.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
I = sh("loginctl list-sessions --no-legend | awk '$3==\"mike\" && $4==\"seat0\"{print $1}'")
def st(): return 'LockedHint %s VT %s' % (sh('loginctl show-session %s -p LockedHint --value' % I), sh('cat /sys/class/tty/tty0/active'))
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
print('%s unity %s; %s' % (tag, sh("dpkg-query -W -f '${Version}' unity"), st()), flush=True); i = 0
def press(what, key, d, esc=True):
    global i
    i += 1; time.sleep(1.0); t0 = now(); kb.key('down:super', 'sleep:' + d, key, 'sleep:0.1', 'up:super'); t1 = now(); time.sleep(1.2)
    if esc: kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(0.3)
    print('cycle %3d to %s/%s delay %s layout us press between %s and %s %s' % (i, 'A' if key == 'a' else 'N4', what, d, t0, t1, st()), flush=True)
press('before-lock', 'a', '0.3'); press('before-lock', '4', '0.3')
kb.key('super+l')
for n in range(40):
    time.sleep(0.5)
    if 'LockedHint yes' in st(): break
time.sleep(4); print('after Super+L: %s' % st(), flush=True)
press('while-locked', 'a', '0.3', esc=False); press('while-locked', '4', '0.3', esc=False)
time.sleep(2); kb.key('type:2020', 'enter'); time.sleep(7)
if 'LockedHint yes' in st(): time.sleep(5); kb.key('type:2020', 'enter'); time.sleep(7)
print('after the password: %s' % st(), flush=True); time.sleep(6); kb.shot('%s-unlocked' % tag); print('windows: %s' % [w for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))], flush=True)
press('first-after-unlock', 'a', '0.05'); press('after-unlock', 'a', '0.3'); press('after-unlock', '4', '0.3')
print('end: %s' % st())
