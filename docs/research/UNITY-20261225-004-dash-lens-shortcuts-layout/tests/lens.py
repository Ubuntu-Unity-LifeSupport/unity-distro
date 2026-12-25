#!/usr/bin/python3
# lens.py TAG [REPEATS] - test machine, as mike, session unlocked, no application window open (UNITY-20261225-004):
# which physical key opens the Dash's applications lens with Super, under different layouts. Keys by position on a
# uinput keyboard (keyd.py). For every row a screenshot ~/p4/TAG-ROW-N.png; the caller measures whether the Dash area
# changed against TAG-ref.png and whether the desktop's type-ahead box appeared (the letter went to the desktop).
#   rows: layouts as the only input source, or two sources with the first or the second active
import os, subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; reps = int(sys.argv[2]) if len(sys.argv) > 2 else 3
S = 'org.gnome.desktop.input-sources'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
K = gs('get', S, 'sources')
ROWS = [  # name, sources, index of the active one, physical key, what the key types in that layout
 ('us-keyA',        "[('xkb', 'us')]", 0, 'a', 'a'),
 ('ru+us-ru-keyA',  "[('xkb', 'us'), ('xkb', 'ru')]", 1, 'a', 'Cyrillic ef'),
 ('ru+us-us-keyA',  "[('xkb', 'us'), ('xkb', 'ru')]", 0, 'a', 'a'),
 ('ru-only-keyA',   "[('xkb', 'ru')]", 0, 'a', 'Cyrillic ef'),
 ('fr-keyQ',        "[('xkb', 'fr')]", 0, 'q', 'a (azerty: the key labelled A)'),
 ('fr-keyA',        "[('xkb', 'fr')]", 0, 'a', 'q (azerty: the key labelled Q)'),
 ('de-keyA',        "[('xkb', 'de')]", 0, 'a', 'a'),
]
print('%s unity %s; sources before %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout, K), flush=True)
gs('set', S, 'sources', ROWS[0][1]); gs('set', S, 'current', '0'); time.sleep(3); kb.key('esc'); time.sleep(1); kb.shot('%s-ref' % tag)
for name, src, cur, key, types in ROWS:
    gs('set', S, 'sources', src); time.sleep(1.5); gs('set', S, 'current', str(cur)); time.sleep(2.5)
    q = subprocess.run(['setxkbmap', '-query'], capture_output=True, text=True).stdout
    lay = [l.split()[1] for l in q.splitlines() if l.startswith('layout')][0]
    for r in range(reps):
        kb.key('down:super', 'sleep:0.3', key, 'sleep:0.1', 'up:super'); time.sleep(1.5)
        kb.shot('%s-%s-%d' % (tag, name, r + 1)); kb.key('esc'); time.sleep(1.0); kb.key('esc'); time.sleep(0.8)
    print('  %-16s X layouts %-6s key position %s (types %s): %d pictures' % (name, lay, key.upper(), types, reps), flush=True)
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2)
print('  restored: %s; X layouts %s' % (gs('get', S, 'sources'), [l.split()[1] for l in subprocess.run(['setxkbmap', '-query'], capture_output=True, text=True).stdout.splitlines() if l.startswith('layout')][0]))
