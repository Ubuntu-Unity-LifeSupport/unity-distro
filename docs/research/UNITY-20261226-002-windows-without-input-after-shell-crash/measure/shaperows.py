#!/usr/bin/python3
# shaperows.py TAG NA NB NC - test machine, as mike, session unlocked, DISPLAY set by the caller (UNITY-20261226-002):
# what Unity's input remover leaves on ordinary windows. Passive reads (inshape.py) around ordinary actions.
# A (NA times per program): start the program, read its window, minimize it with Control+Super+Down, read, bring it
#   back with Alt+Tab, read, close it.
# B (NB times per program): the same, but the shell (unity7.service) is restarted while the window is minimized; read
#   while still minimized, bring it back, read.
# C (NC times): two windows open, show desktop (Control+Super+D), read, again, read.
import subprocess, sys, time, os, re
sys.path.insert(0, '/home/mike/p4'); import kb
tag, NA, NB, NC = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4])
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def bg(c): subprocess.Popen(c, shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
def wid(cls):
    for l in sh('python3 /home/mike/p4/inshape.py').splitlines():
        if (' %s ' % cls) in l: return l.split()[0]
    return None
def rd(w, what):
    l = sh('python3 /home/mike/p4/inshape.py %s' % w) if w else 'no window'
    m = re.search(r'(IsViewable|IsUnMapped|IsUnmapped|IsUnviewable)\s+input: (.*?); bounding rects (\S+); state \[(.*?)\]; saved-shape property: (.*)', l)
    s = '%s | input %s | bounding %s | state [%s] | saved %s' % (m.group(1), m.group(2), m.group(3), m.group(4), m.group(5)) if m else l
    print('    %-26s %s' % (what, s), flush=True); return (m.group(2), m.group(5)) if m else (None, None)
def comp(): return sh('pidof compiz')
S = time.strftime('%Y-%m-%d %H:%M:%S'); bad = []
print('%s unity %s compiz %s; start %s; compiz pid %s; display %s' % (tag, sh("dpkg-query -W -f '${Version}' unity"), sh("dpkg-query -W -f '${Version}' compiz-core"), sh('date -u +%T'), comp(), os.environ.get('DISPLAY')), flush=True)
PROG = [('xterm', 'XTerm', 'xterm'), ('pluma', 'Pluma', 'pluma')]  # xeyes and oclock do not take the focus, so the minimize key does not reach them; show desktop (C) covers them
def cycle(row, k, cmd, cls, proc, restart):
    bg(cmd); time.sleep(5 if proc == 'pluma' else 3); w = wid(cls); print('  %s %s run %d: window %s' % (row, proc, k, w), flush=True)
    a = rd(w, 'open')
    kb.key('down:ctrl', 'down:super', 'down', 'up:super', 'up:ctrl'); time.sleep(2); b = rd(w, 'minimized')
    if restart:
        p0 = comp(); sh('systemctl --user restart unity7.service'); time.sleep(12); print('    shell restarted: compiz %s -> %s' % (p0, comp()), flush=True); c = rd(w, 'minimized, after restart')
    kb.key('down:alt', 'tab', 'up:alt'); time.sleep(2.5); d = rd(w, 'brought back')
    if d[0] != a[0] or d[1] != 'absent': bad.append('%s %s run %d: open "%s", brought back "%s", saved %s' % (row, proc, k, a[0], d[0], d[1]))
    for p in sh('pidof %s' % proc).split(): os.kill(int(p), 15)
    time.sleep(1.5)
for cmd, cls, proc in PROG:
    for k in range(1, NA + 1): cycle('A', k, cmd, cls, proc, False)
for cmd, cls, proc in PROG:
    for k in range(1, NB + 1): cycle('B', k, cmd, cls, proc, True)
for k in range(1, NC + 1):
    bg('xterm'); bg('xeyes'); time.sleep(4); w1, w2 = wid('XTerm'), wid('XEyes'); print('  C run %d: windows %s %s' % (k, w1, w2), flush=True)
    a1, a2 = rd(w1, 'xterm open'), rd(w2, 'xeyes open')
    kb.key('down:ctrl', 'down:super', 'd', 'up:super', 'up:ctrl'); time.sleep(2.5); rd(w1, 'xterm, desktop shown'); rd(w2, 'xeyes, desktop shown')
    kb.key('down:ctrl', 'down:super', 'd', 'up:super', 'up:ctrl'); time.sleep(2.5); d1, d2 = rd(w1, 'xterm, back'), rd(w2, 'xeyes, back')
    if d1[0] != a1[0] or d2[0] != a2[0] or d1[1] != 'absent' or d2[1] != 'absent': bad.append('C run %d: %s %s' % (k, d1, d2))
    for p in sh('pidof xterm xeyes').split(): os.kill(int(p), 15)
    time.sleep(1.5)
print('%s end %s; compiz pid %s; rows where the window did not come back as it was: %d %s; abort lines in the journal: %s' % (tag, sh('date -u +%T'), comp(), len(bad), bad, sh("journalctl -b --since '%s' --no-pager | grep -c 'invalid pointer'" % S)))
