#!/usr/bin/python3
# shortcuts.py TAG - test machine, as mike, session unlocked, the settings window open (UNITY-20261225-008): every
# Super shortcut once, and the taps, with us and with ru active; a screenshot TAG-LAYOUT-NN-name.png 1.5 s after each,
# then Escape twice. The keys follow Super by 0.3 s unless the name says otherwise. No tracer.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; S = 'org.gnome.desktop.input-sources'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
def sk(k): return ['down:super', 'sleep:0.3', k, 'sleep:0.1', 'up:super']
ROWS = [('super-tap', ['down:super', 'sleep:0.08', 'up:super']), ('super-a', sk('a')), ('super-f', sk('f')), ('super-m', sk('m')), ('super-c', sk('c')), ('super-v', sk('v')),
        ('super-4-running-app', sk('4')), ('super-s', sk('s')), ('super-w', sk('w')), ('super-d', sk('d')), ('super-d-again', sk('d')),
        ('super-tab', sk('tab')), ('super-hold-1.5s', ['down:super', 'sleep:1.5']), ('super-hold-then-esc', ['esc', 'sleep:0.5', 'up:super']),
        ('super-a-quick-0.05', ['down:super', 'sleep:0.05', 'a', 'sleep:0.1', 'up:super']), ('super-4-quick-0.05', ['down:super', 'sleep:0.05', '4', 'sleep:0.1', 'up:super']),
        ('super-tab-held-repeat', ['down:super', 'sleep:0.3', 'down:tab', 'sleep:1.2', 'up:tab', 'sleep:0.1', 'up:super']),
        ('alt-tap', ['down:alt', 'sleep:0.08', 'up:alt']), ('alt-tab', ['down:alt', 'sleep:0.2', 'tab', 'sleep:0.6']), ('alt-tab-release', ['up:alt'])]
K = gs('get', S, 'sources'); print('%s unity %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout), flush=True)
gs('set', S, 'sources', "[('xkb', 'us'), ('xkb', 'ru')]"); gs('set', S, 'current', '0'); time.sleep(4)
kb.key('esc'); time.sleep(0.5); kb.key(*sk('4')); time.sleep(6); print('windows: %s' % clients(), flush=True)
for li, lay in enumerate(('us', 'ru')):
    gs('set', S, 'current', str(li)); time.sleep(4)
    for n, (name, toks) in enumerate(ROWS):
        time.sleep(0.8); kb.key(*toks); time.sleep(1.5); kb.shot('%s-%s-%02d-%s' % (tag, lay, n + 1, name))
        if name not in ('super-hold-1.5s', 'alt-tab'): kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(0.4)
    print('%s: %d pictures; windows %s' % (lay, len(ROWS), clients()), flush=True)
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2); print('restored: %s' % gs('get', S, 'sources'))
