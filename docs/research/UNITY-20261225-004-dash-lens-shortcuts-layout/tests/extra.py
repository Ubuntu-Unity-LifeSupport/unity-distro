#!/usr/bin/python3
# extra.py TAG - test machine, as mike, session unlocked, no application window open (UNITY-20261225-004): rows beside
# the lens keys, with us and with ru active. Keys by position on a uinput keyboard. One picture per row, TAG-LAYOUT-row.png.
#   overlay: Super held 2 s (the shortcut hints and the launcher's numbers)        trash: Super+T (a launcher letter)
#   dashopen_f: Super tap opens the Dash, then Super+F inside it (must switch to the files lens)
#   super_d: a Super+letter that is no shortcut (the letter goes to the focused window, as before)
import os, subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; S = 'org.gnome.desktop.input-sources'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
def lay(): return [l.split()[1] for l in subprocess.run(['setxkbmap', '-query'], capture_output=True, text=True).stdout.splitlines() if l.startswith('layout')][0]
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
K = gs('get', S, 'sources'); gs('set', S, 'sources', "[('xkb', 'us'), ('xkb', 'ru')]"); time.sleep(2)
print('%s unity %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout), flush=True)
for cur, name in ((0, 'us'), (1, 'ru')):
    gs('set', S, 'current', str(cur)); time.sleep(2.5); kb.key('esc'); time.sleep(0.8); kb.shot('%s-%s-ref' % (tag, name))
    kb.key('down:super', 'sleep:2.0'); kb.shot('%s-%s-overlay' % (tag, name)); kb.key('up:super'); time.sleep(1.2); kb.key('esc'); time.sleep(1)
    c0 = clients(); kb.key('down:super', 'sleep:0.3', 't', 'sleep:0.1', 'up:super'); time.sleep(3); c1 = clients(); kb.shot('%s-%s-trash' % (tag, name))
    print('  %s (X list %s): Super+T new window: %s' % (name, lay(), [w for w in c1 if w not in c0] or 'none'), flush=True)
    kb.key('ctrl+w'); time.sleep(1.5)
    kb.key('super'); time.sleep(1.5); kb.shot('%s-%s-dash' % (tag, name))
    kb.key('down:super', 'sleep:0.3', 'f', 'sleep:0.1', 'up:super'); time.sleep(1.5); kb.shot('%s-%s-dashopen_f' % (tag, name)); kb.key('esc'); time.sleep(0.9); kb.key('esc'); time.sleep(0.8)
    kb.key('down:super', 'sleep:0.3', 'd', 'sleep:0.1', 'up:super'); time.sleep(1.5); kb.shot('%s-%s-super_d' % (tag, name)); kb.key('esc'); time.sleep(0.8)
    for n in ('1', '4'):
        c0 = clients(); kb.key('down:super', 'sleep:0.7', n, 'sleep:0.1', 'up:super'); time.sleep(6 if n == '1' else 4); c1 = clients()
        print('  %s: Super+%s new window: %s' % (name, n, [w for w in c1 if w not in c0] or 'none'), flush=True)
        kb.key('ctrl+q' if n == '1' else 'alt+f4'); time.sleep(2)
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2)
for p in subprocess.run(['pidof', 'soffice.bin'], capture_output=True, text=True).stdout.split(): os.kill(int(p), 15)
print('  restored: %s' % gs('get', S, 'sources'))
