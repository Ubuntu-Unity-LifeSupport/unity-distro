#!/usr/bin/python3
# owed3.py TAG - test machine, as mike, session unlocked, the settings window open (UNITY-20261225-008): three rows
# the design named and the first runs left out. (a) Super+Space with the sources us, ru: the current source is read
# after each press, then Super, A at 0.05 s (a picture 1.5 s later), 3 times in each layout. (b) Super with 1, 8 and 9
# at 0.05 s, 3 each. (c) Alt+F2 (picture), Escape (picture). One "cycle" line per timed press for count.bt.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; S = 'org.gnome.desktop.input-sources'
def sh(*a): return subprocess.run(list(a), capture_output=True, text=True).stdout.strip()
def gs(*a): return sh('gsettings', *a)
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
def src(): return 'current %s, X %s' % (gs('get', S, 'current'), ' '.join(sh('sh', '-c', 'xset -q | grep -o "Group 2: *[a-z]*"').split()))
K = gs('get', S, 'sources'); i = 0
print('%s unity %s; sources before %s; windows %s' % (tag, sh('dpkg-query', '-W', '-f', '${Version}', 'unity'), K, clients()), flush=True)
gs('set', S, 'sources', "[('xkb', 'us'), ('xkb', 'ru')]"); time.sleep(1.2); gs('set', S, 'current', '0'); time.sleep(2.5); kb.key('esc'); time.sleep(1)
print('sources us, ru; %s' % src(), flush=True)
def press(name, key, lay):
    global i
    i += 1; time.sleep(1.0); t0 = now(); kb.key('down:super', 'sleep:0.05', key, 'sleep:0.1', 'up:super'); t1 = now(); time.sleep(1.5); kb.shot('%s-%02d-%s' % (tag, i, name)); w = clients()
    kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(0.5)
    print('cycle %3d to %s delay 0.05 layout %s press between %s and %s windows %d' % (i, name, lay, t0, t1, len(w)), flush=True)
for r in range(3):
    for lay in ('ru', 'us'):
        kb.key('down:super', 'sleep:0.3', 'space', 'sleep:0.1', 'up:super'); time.sleep(1.5); print('after Super+Space: %s (expected %s)' % (src(), lay), flush=True)
        kb.key('esc'); time.sleep(0.5); press('A/super-a-%s' % lay, 'a', lay)
for k in ('1', '8', '9'):
    for r in range(3): press('N/super-%s' % k, k, 'us'); time.sleep(2)
print('windows after the numbers: %s' % clients(), flush=True)
kb.key('down:alt', 'sleep:0.1', 'f2', 'sleep:0.1', 'up:alt'); time.sleep(2); kb.shot('%s-alt-f2' % tag); kb.key('esc'); time.sleep(1.5); kb.shot('%s-alt-f2-esc' % tag); kb.key('esc')
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2)
print('restored: %s; %s; windows at the end: %s' % (gs('get', S, 'sources'), src(), clients()))
