#!/usr/bin/python3
# layout.py TAG - test machine, as mike, session unlocked, desktop focused (UNITY-20261225-008): the key code behind
# the lens letter changes with the layout. Sources us+fr. Steps, each "Super, key 0.3 s later":
#   us: key at A (code 38); switch to fr (gsettings, 4 s); fr: key at Q (code 24, the key labelled A); fr again;
#   switch to us; us: key at A; us again. One line per press with clock values for count.bt.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; S = 'org.gnome.desktop.input-sources'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
def lay(): return [l.split()[1] for l in subprocess.run(['setxkbmap', '-query'], capture_output=True, text=True).stdout.splitlines() if l.startswith('layout')][0]
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
K = gs('get', S, 'sources'); print('%s unity %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout), flush=True)
gs('set', S, 'sources', "[('xkb', 'us'), ('xkb', 'fr')]"); gs('set', S, 'current', '0'); time.sleep(4); kb.key('esc'); time.sleep(1); i = 0
for cur, key, what in (('0', 'a', 'us-keyA'), ('0', 'a', 'us-keyA-again'), ('1', 'q', 'fr-keyQ'), ('1', 'q', 'fr-keyQ-again'), ('0', 'a', 'us-keyA-back'), ('0', 'a', 'us-keyA-back-again')):
    i += 1; gs('set', S, 'current', cur); time.sleep(4); t0 = now()
    kb.key('down:super', 'sleep:0.3', key, 'sleep:0.1', 'up:super'); t1 = now(); time.sleep(1.2); l = lay(); kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(0.3)
    print('cycle %3d to %s delay 0.3 layout %s press between %s and %s' % (i, what, l, t0, t1), flush=True)
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2); print('restored: %s' % gs('get', S, 'sources'))
