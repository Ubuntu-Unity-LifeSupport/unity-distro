#!/usr/bin/python3
# afterswitch2.py TAG [REPEATS] - test machine, as mike, session unlocked, no application window open
# (UNITY-20261225-008): is the first Super shortcut after a layout switch sometimes lost, and for which shortcuts?
# Sources us+ru; the switch is Super+Space (only the active source changes); the shortcut follows 1.0 s later.
# Four rows, REPEATS times each (default 10), interleaved:
#   to ru, Super+A   (lens: the key code step of +unity28)       to us, Super+A   (lens: the old comparison by name)
#   to ru, Super+T   (launcher: its own key code comparison)      to us, Super+T
# Super+A is read from a screenshot TAG-row-N.png (the Dash area against TAG-ref.png, the desktop's type-ahead box);
# Super+T from the window list; the trash window is closed with Ctrl+W after the layout was put to us, and the
# script checks that it is gone.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; reps = int(sys.argv[2]) if len(sys.argv) > 2 else 10; S = 'org.gnome.desktop.input-sources'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
def lay(): return [l.split()[1] for l in subprocess.run(['setxkbmap', '-query'], capture_output=True, text=True).stdout.splitlines() if l.startswith('layout')][0].split(',')[0]
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
K = gs('get', S, 'sources')
print('%s unity %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout), flush=True)
gs('set', S, 'sources', "[('xkb', 'us'), ('xkb', 'ru')]"); gs('set', S, 'current', '0'); time.sleep(3); kb.key('esc'); time.sleep(1); kb.shot('%s-ref' % tag)
def put(l):   # make l active without the switch key, and wait
    gs('set', S, 'current', '0' if l == 'us' else '1'); time.sleep(3)
res = {}
for r in range(reps):
    for target in ('ru', 'us'):
        other = 'us' if target == 'ru' else 'ru'
        # Super+A
        put(other); kb.key('super+space'); time.sleep(1.0); l = lay()
        kb.key('down:super', 'sleep:0.3', 'a', 'sleep:0.1', 'up:super'); time.sleep(1.5); kb.shot('%s-%s-a-%d' % (tag, target, r + 1))
        kb.key('esc'); time.sleep(0.8); kb.key('esc'); time.sleep(0.6)
        # Super+T
        put(other); kb.key('super+space'); time.sleep(1.0); l2 = lay(); c0 = clients()
        kb.key('down:super', 'sleep:0.3', 't', 'sleep:0.1', 'up:super'); time.sleep(2.5); c1 = clients(); opened = bool([w for w in c1 if w not in c0])
        put('us'); kb.key('ctrl+w'); time.sleep(1.5); left = [w for w in clients() if w not in c0]
        if left: kb.key('ctrl+w'); time.sleep(1.5); left = [w for w in clients() if w not in c0]
        res.setdefault(target, []).append(opened)
        print('  rep %2d to %s: layout at Super+A %s, at Super+T %s; Super+T opened the trash: %s; trash closed afterwards: %s' % (r + 1, target, l, l2, opened, not left), flush=True)
for t in ('ru', 'us'): print('  to %s: Super+T opened the trash %d of %d' % (t, sum(res[t]), len(res[t])))
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2); print('  restored: %s' % gs('get', S, 'sources'))
