#!/usr/bin/python3
# afterswitch.py TAG [REPEATS] - test machine, as mike, session unlocked, no application window open
# (UNITY-20261225-004): does a Super shortcut work right after the layout was switched to ru? Keys by position on a
# uinput keyboard. Sources us+ru. For each delay D after the switch to ru: Super+A (a lens: the new key code step) and
# Super+T (the launcher's trash: its own key code comparison), REPEATS times each (default 4).
#   switch "key":  Super+Space, as a user switches (only the active source changes)
#   switch "list": the list of sources is set anew and then the active one, as the lens2.py rows do
# One screenshot per press, TAG-switch-key-D-N.png, 1.5 s after the shortcut (the trash rows are read from the
# window list instead). The layout is put back to us before every repetition.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; reps = int(sys.argv[2]) if len(sys.argv) > 2 else 4; S = 'org.gnome.desktop.input-sources'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
def lay(): return [l.split()[1] for l in subprocess.run(['setxkbmap', '-query'], capture_output=True, text=True).stdout.splitlines() if l.startswith('layout')][0]
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
K = gs('get', S, 'sources'); US_RU = "[('xkb', 'us'), ('xkb', 'ru')]"
print('%s unity %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout), flush=True)
gs('set', S, 'sources', US_RU); gs('set', S, 'current', '0'); time.sleep(3); kb.key('esc'); time.sleep(1); kb.shot('%s-ref' % tag)
def to_us():
    gs('set', S, 'sources', US_RU); gs('set', S, 'current', '0'); time.sleep(3.5)
def switch(how):
    if how == 'key': kb.key('super+space')
    else:
        gs('set', S, 'sources', "[('xkb', 'us')]"); time.sleep(1.2); gs('set', S, 'sources', US_RU); time.sleep(1.2); gs('set', S, 'current', '1')
for how in ('key', 'list'):
    for d in (0.3, 0.6, 1.0, 2.0, 4.0):
        ok_t = 0
        for r in range(reps):
            to_us(); switch(how); time.sleep(d); l = lay()
            kb.key('down:super', 'sleep:0.3', 'a', 'sleep:0.1', 'up:super'); time.sleep(1.5); kb.shot('%s-%s-a-%s-%d' % (tag, how, d, r + 1))
            kb.key('esc'); time.sleep(0.8); kb.key('esc'); time.sleep(0.6)
            to_us(); switch(how); time.sleep(d); c0 = clients()
            kb.key('down:super', 'sleep:0.3', 't', 'sleep:0.1', 'up:super'); time.sleep(2.5); c1 = clients(); ok_t += bool([w for w in c1 if w not in c0])
            kb.key('ctrl+w'); time.sleep(1.2)
        print('  switch by %-4s, %.1f s later (X list then %s): Super+T opened the trash %d of %d; Super+A: see pictures' % (how, d, l, ok_t, reps), flush=True)
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2); print('  restored: %s' % gs('get', S, 'sources'))
