#!/usr/bin/python3
# lens2.py TAG - test machine, as mike, session unlocked, no application window open (UNITY-20261225-004): which
# physical key opens which lens of the Dash with Super, under different layouts. Keys by position on a uinput keyboard
# (keyd.py). One screenshot per row, ~/p4/TAG-NN-name.png, taken 1.5 s after the key; TAG-00-ref.png is the empty
# desktop. The caller reads from the pictures whether the Dash opened, which lens (the search field's hint, compared
# with the us rows of the same letter) and whether the desktop's type-ahead box appeared.
#   key names are US positions: a f m c v q semicolon (azerty's M) ...
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; S = 'org.gnome.desktop.input-sources'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
def lay(): return [l.split()[1] for l in subprocess.run(['setxkbmap', '-query'], capture_output=True, text=True).stdout.splitlines() if l.startswith('layout')][0]
K = gs('get', S, 'sources')
SETS = [  # label, sources, active index, keys to press (US positions)
 ('us',        'us',       0, 'a f m c v'),
 ('usru-ru',   'us,ru',    1, 'a f m c v'),
 ('ruus-ru',   'ru,us',    0, 'a f m'),
 ('ru',        'ru',       0, 'a f m'),
 ('usru-us',   'us,ru',    0, 'a m'),
 ('fr',        'fr',       0, 'q a semicolon m f'),
 ('frus-fr',   'fr,us',    0, 'q a'),
 ('frru-fr',   'fr,ru',    0, 'q a'),
 ('frru-ru',   'fr,ru',    1, 'q a'),
 ('de',        'de',       0, 'a m'),
 ('gr',        'gr',       0, 'a f'),
]
print('%s unity %s; sources before %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout, K), flush=True)
gs('set', S, 'sources', "[('xkb', 'us')]"); gs('set', S, 'current', '0'); time.sleep(3); kb.key('esc'); time.sleep(1); kb.shot('%s-00-ref' % tag); n = 0
for label, src, cur, keys in SETS:
    gs('set', S, 'sources', '[' + ', '.join("('xkb', '%s')" % x for x in src.split(',')) + ']'); time.sleep(1.2); gs('set', S, 'current', str(cur)); time.sleep(2.5)
    for key in keys.split():
        n += 1; name = '%s-%02d-%s-key_%s' % (tag, n, label, key)
        kb.key('down:super', 'sleep:0.3', key, 'sleep:0.1', 'up:super'); time.sleep(1.5); kb.shot(name)
        kb.key('esc'); time.sleep(0.9); kb.key('esc'); time.sleep(0.7)
        print('  %02d sources %-6s active %-2s X list %-6s key at the US position %-9s -> %s.png' % (n, src, src.split(',')[cur], lay(), key, name), flush=True)
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2)
print('  restored: %s; X list %s' % (gs('get', S, 'sources'), lay()))
