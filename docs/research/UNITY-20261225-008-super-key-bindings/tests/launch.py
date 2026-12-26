#!/usr/bin/python3
# launch.py TAG REPS - test machine, as mike, session unlocked, no application window open (UNITY-20261225-008):
# us layout, no switch: Super down, the key D seconds later (0.05, 0.3), Super up; keys A (a lens) and T (the
# launcher's trash). The reader takes from the trace whether unity received the key press. After a T cycle the trash
# window is closed with Ctrl+W and the script waits until it is gone.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; reps = int(sys.argv[2]); S = 'org.gnome.desktop.input-sources'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
K = gs('get', S, 'sources')
print('%s unity %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout), flush=True)
gs('set', S, 'sources', "[('xkb', 'us'), ('xkb', 'ru')]"); gs('set', S, 'current', '0'); time.sleep(4); kb.key('esc'); time.sleep(1); c0 = clients(); i = 0
for r in range(reps):
    for key in ('a', 't'):
        for d in ('0.05', '0.3'):
            i += 1; time.sleep(0.8); t0 = now()
            kb.key('down:super', 'sleep:' + d, key, 'sleep:0.1', 'up:super'); t1 = now(); time.sleep(1.5)
            new = [w for w in clients() if w not in c0]
            if key == 'a': kb.key('esc'); time.sleep(0.6); kb.key('esc'); time.sleep(0.4)
            else:
                time.sleep(1.5); new = [w for w in clients() if w not in c0]; kb.key('esc'); time.sleep(0.5); n = 0
                while [w for w in clients() if w not in c0] and n < 5: kb.key('ctrl+w'); time.sleep(2.0); n += 1
            print('cycle %3d to %s delay %s layout us press between %s and %s new-windows %d left %d' % (i, key.upper() + '/letter-after-' + d, d, t0, t1, len(new), len([w for w in clients() if w not in c0])), flush=True)
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2); print('restored: %s' % gs('get', S, 'sources'))
