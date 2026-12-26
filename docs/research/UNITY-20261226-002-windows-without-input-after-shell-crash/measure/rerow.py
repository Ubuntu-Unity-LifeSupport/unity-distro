#!/usr/bin/python3
# rerow.py TAG RUNS [ROWS] - test machine, as mike, session unlocked (UNITY-20261226-002): a recovered window used
# again. Rows: C (nothing before), S (desktop shown, shell killed), M (minimized, shell killed), then for each:
#  1 Alt+Tab, typed command; 2 minimize by the key, read, back by Alt+Tab, read, typed command;
#  3 minimize by the launcher shortcut (option launcher-minimize-window on), read, back by the launcher, read, typed;
#  4 show desktop, read, show desktop again, read, typed. Marks carry the monotonic clock for the trace.
import subprocess, sys, time, os, re
sys.path.insert(0, '/home/mike/p4'); import kb
tag, runs, rows = sys.argv[1], int(sys.argv[2]), (sys.argv[3] if len(sys.argv) > 3 else 'CSM')
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def mark(s): print('%d MARK %s' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), s), flush=True)
def read(w):
    l = re.sub(r'\s+', ' ', sh('python3 /home/mike/p4/inshape.py %s' % w))
    act = sh('xprop -root _NET_ACTIVE_WINDOW').split()[-1]
    return dict(whole='input: whole window' in l, empty='EMPTY' in l, hidden='HIDDEN' in l, view='IsViewable' in l,
                prop='property: absent' not in l, wm=sh("xprop -id %s WM_STATE | grep 'window state' | awk '{print $3}'" % w),
                active=int(act, 16) == int(w, 16))
def good(r): return r['whole'] and r['view'] and not r['hidden'] and not r['prop'] and r['wm'] == 'Normal'
n = [0]
def typed():
    n[0] += 1; f = 're%d' % n[0]; sh('rm -f /tmp/' + f)
    kb.key('type:touch', 'space', 'slash', 'type:tmp', 'slash', 'type:' + f, 'enter'); time.sleep(0.8)
    ok = os.path.exists('/tmp/' + f); sh('rm -f /tmp/' + f); return ok
def step(what, keys, wait=2.2):
    mark('do ' + what); kb.key(*keys); time.sleep(wait)
AT = ('down:alt', 'tab', 'up:alt'); MIN = ('down:ctrl', 'down:super', 'down', 'up:super', 'up:ctrl')
SD = ('down:ctrl', 'down:super', 'd', 'up:super', 'up:ctrl')
tot = {}
def note(row, what, ok, r):
    tot.setdefault((row, what), []).append(ok); mark('  %s %s: %s  %s' % (row, what, 'ok' if ok else 'NOT OK', r))
mark('%s unity %s; library %s; %s' % (tag, sh("dpkg-query -W -f '${Version}' unity"), sh('sha256sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so')[:16], sh('date -u +%T')))
for row in rows:
    for k in range(runs):
        subprocess.Popen('xterm -T re-%s' % row, shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); time.sleep(3)
        w = [l.split()[0] for l in sh('python3 /home/mike/p4/inshape.py').splitlines() if ' XTerm ' in l][0]
        mark('row %s run %d window %s' % (row, k + 1, w))
        if row != 'C':
            step('hide', SD if row == 'S' else MIN); p0 = sh('pidof compiz'); mark('kill -KILL %s' % p0); os.kill(int(p0), 9); time.sleep(12)
            r = read(w); note(row, '0 back after the kill', good(r), r); step('Alt+Tab', AT)
        r = read(w); note(row, '1 active, typed', good(r) and r['active'] and typed(), r)
        L = None
        for name, a, b in (('2 minimized by the key / Alt+Tab', MIN, AT), ('3 minimized by the launcher / launcher', 'L', 'L'), ('4 show desktop / again', SD, SD)):
            if a == 'L':
                if L is None:
                    pos = [i for i in range(1, 10)]
                    L = os.environ.get('LAUNCH', '5')
                a = b = ('down:super', 'sleep:0.5', L, 'sleep:0.1', 'up:super')
            step(name + ' (hide)', a, 2.5); r = read(w); note(row, name + ' - hidden', r['empty'] and r['hidden'] and r['prop'], r)
            step(name + ' (back)', b, 2.5); r = read(w); note(row, name + ' - back', good(r) and r['active'] and typed(), r)
        for p in sh('pidof xterm').split(): os.kill(int(p), 15)
        time.sleep(1.5)
for (row, what), v in tot.items(): mark('SUM %s %s: %d of %d' % (row, what, sum(v), len(v)))
