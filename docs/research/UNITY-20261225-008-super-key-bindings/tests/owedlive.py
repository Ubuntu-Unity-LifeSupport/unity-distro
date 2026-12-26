#!/usr/bin/python3
# owedlive.py TAG - test machine, as mike, session unlocked, the settings window open (UNITY-20261225-008), on the
# published build: rows the design named that were still owed. (t) Super, T at 0.3 s, 3 times. (r) with ru active
# (sources ru, us): Super then Shift+4, keypad 4, Shift+keypad 4 at 0.05 s, 3 each. (n) an application that was never
# in the launcher is added after the last numbered icon: Super, 5 at 0.3 s (the first Super press after the change),
# then twice at 0.05 s; the icon is taken out again: Super, 5 at 0.3 s twice. One "cycle" line per press for count.bt.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; S = 'org.gnome.desktop.input-sources'; L = 'com.canonical.Unity.Launcher'
def sh(*a): return subprocess.run(list(a), capture_output=True, text=True).stdout.strip()
def gs(*a): return sh('gsettings', *a)
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
i = 0
def press(name, toks, d, lay='us', wait=1.5):
    global i
    i += 1; time.sleep(1.0); t0 = now(); kb.key(*(['down:super', 'sleep:' + d] + toks + ['sleep:0.1', 'up:super'])); t1 = now(); time.sleep(wait); w = clients()
    kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(0.5)
    print('cycle %3d to %s-after-%s delay %s layout %s press between %s and %s windows %d' % (i, name, d, d, lay, t0, t1, len(w)), flush=True)
print('%s unity %s; windows %s' % (tag, sh('dpkg-query', '-W', '-f', '${Version}', 'unity'), clients()), flush=True)
for r in range(3): press('T/super-t', ['t'], '0.3', wait=4)
print('windows after Super+T: %s' % clients(), flush=True)
K = gs('get', S, 'sources'); gs('set', S, 'sources', "[('xkb', 'ru'), ('xkb', 'us')]"); time.sleep(1.2); gs('set', S, 'current', '0'); time.sleep(2.5)
print('sources ru, us; current %s' % gs('get', S, 'current'), flush=True)
for r in range(3):
    for name, toks in (('shift-4', ['down:shift', '4', 'up:shift']), ('kp4', ['kp4']), ('shift-kp4', ['down:shift', 'kp4', 'up:shift'])): press('N4/' + name, toks, '0.05', 'ru')
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2.5); print('sources restored: %s; windows %s' % (gs('get', S, 'sources'), clients()), flush=True)
F = gs('get', L, 'favorites'); fav = eval(F.replace('@as ', '')); k = max(n for n, f in enumerate(fav) if f.startswith('application://'))
new = fav[:k + 1] + ['application://org.gnome.Terminal.desktop'] + fav[k + 1:]; gs('set', L, 'favorites', str(new)); time.sleep(4)
print('icon added: %s' % ('org.gnome.Terminal.desktop' in gs('get', L, 'favorites')), flush=True); kb.shot(tag + '-icon-added')
press('N5/new-first', ['5'], '0.3', wait=5); press('N5/new', ['5'], '0.05', wait=3); press('N5/new', ['5'], '0.05', wait=3)
print('windows after the new icon presses: %s' % clients(), flush=True)
gs('set', L, 'favorites', F); time.sleep(4); print('favourites restored: %s' % (gs('get', L, 'favorites') == F), flush=True)
press('N5/removed-first', ['5'], '0.3'); press('N5/removed', ['5'], '0.3')
print('windows at the end: %s' % clients())
