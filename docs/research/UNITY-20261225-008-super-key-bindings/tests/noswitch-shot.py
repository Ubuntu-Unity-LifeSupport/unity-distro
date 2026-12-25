#!/usr/bin/python3
# noswitch-shot.py TAG REPS - as noswitch.py, layout us only, NO trace running: one screenshot per press
# (TAG-D-N.png) 1.2 s after it; the caller reads whether the Dash opened or the letter went to the desktop.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; reps = int(sys.argv[2]); S = 'org.gnome.desktop.input-sources'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
K = gs('get', S, 'sources')
print('%s unity %s; tracer running: %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout, subprocess.run(['pidof', 'bpftrace'], capture_output=True, text=True).stdout.strip() or 'no'), flush=True)
gs('set', S, 'sources', "[('xkb', 'us'), ('xkb', 'ru')]"); gs('set', S, 'current', '0'); time.sleep(4); kb.key('esc'); time.sleep(1); kb.shot('%s-ref' % tag)
for r in range(reps):
    for d in ('0.02', '0.05', '0.15', '0.3'):
        time.sleep(0.8); kb.key('down:super', 'sleep:' + d, 'a', 'sleep:0.1', 'up:super'); time.sleep(1.2); kb.shot('%s-%s-%d' % (tag, d, r + 1))
        kb.key('esc'); time.sleep(0.6); kb.key('esc'); time.sleep(0.4)
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2); print('restored: %s' % gs('get', S, 'sources'))
