#!/usr/bin/python3
# killrows.py TAG N - test machine, as mike, session unlocked, DISPLAY set by the caller (UNITY-20261226-002): what a
# window is left with when the shell ends abruptly (kill -KILL of the session's compiz; systemd restarts unity7) -
# allowed for this test by the project owner on 2026-12-26. Passive reads (inshape.py, xprop) before and after.
# S (N runs): a terminal open, the desktop shown (Control+Super+D), the shell killed.
# M (N runs): a terminal minimized (Control+Super+Down), the shell killed.
# C (N runs): a terminal open and focused, the shell killed (control).
# After each: is the window drawn, its input shape, the saved-shape property, WM_STATE, _NET_WM_STATE; a command typed
# on the uinput keyboard (does a key reach it); then the repairs: show desktop twice; Alt+Tab to it; minimize and bring
# back. No pointer device is used: "takes clicks" is read from the input shape (empty = no pointer event can reach it).
import subprocess, sys, time, os, re
sys.path.insert(0, '/home/mike/p4'); import kb
tag, N = sys.argv[1], int(sys.argv[2])
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def bg(c): subprocess.Popen(c, shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
def wid(cls):
    for l in sh('python3 /home/mike/p4/inshape.py').splitlines():
        if (' %s ' % cls) in l: return l.split()[0]
    return None
def rd(w, what):
    l = sh('python3 /home/mike/p4/inshape.py %s' % w) if w else 'no window'
    m = re.search(r'(IsViewable|IsUnMapped|IsUnmapped|IsUnviewable)\s+input: (.*?); bounding rects (\S+); state \[(.*?)\]; saved-shape property: (.*)', l)
    ws = sh("xprop -id %s WM_STATE 2>/dev/null | grep 'window state' | awk '{print $3}'" % w) if w else '?'
    act = sh("xprop -root _NET_ACTIVE_WINDOW | sed 's/.*# //'")
    s = '%s | input %s | state [%s] | WM_STATE %s | saved %s | active window %s' % (m.group(1), m.group(2), m.group(4), ws or 'absent', m.group(5), 'this one' if w and int(act, 16) == int(w, 16) else act) if m else l
    print('    %-34s %s' % (what, s), flush=True); return m.group(2) if m else None
def typed(k, what):
    f = '/tmp/kr%s%s' % (re.sub('[^a-z0-9]', '', tag), k)
    try: os.remove(f)
    except OSError: pass
    kb.key('type:touch', 'space', 'slash', 'type:tmp', 'slash', 'type:' + os.path.basename(f), 'enter'); time.sleep(1.2)
    r = os.path.exists(f); print('    %-34s command typed on the keyboard ran in the terminal: %s' % (what, 'yes' if r else 'NO'), flush=True); return r
def comp(): return sh('pidof compiz')
S0 = time.strftime('%Y-%m-%d %H:%M:%S'); res = {'S': [], 'M': [], 'C': []}
print('%s unity %s compiz %s; start %s; compiz pid %s; display %s' % (tag, sh("dpkg-query -W -f '${Version}' unity"), sh("dpkg-query -W -f '${Version}' compiz-core"), sh('date -u +%T'), comp(), os.environ.get('DISPLAY')), flush=True)
def run(row, k):
    bg('xterm -T kr-%s%d' % (row, k)); time.sleep(3); w = wid('XTerm'); print('  %s run %d: window %s' % (row, k, w), flush=True)
    rd(w, 'open')
    if row == 'S': kb.key('down:ctrl', 'down:super', 'd', 'up:super', 'up:ctrl'); time.sleep(2.5); rd(w, 'desktop shown')
    if row == 'M': kb.key('down:ctrl', 'down:super', 'down', 'up:super', 'up:ctrl'); time.sleep(2.5); rd(w, 'minimized')
    p0 = comp(); os.kill(int(p0), 9); t = time.time()
    for i in range(100):
        time.sleep(0.2); p1 = comp()
        if p1 and p1 != p0: break
    time.sleep(10); print('    shell killed: compiz %s -> %s (new pid seen after %.1f s)' % (p0, comp(), time.time() - t - 10), flush=True)
    a = rd(w, 'after the new shell started'); kb.shot('%s-%s%d-after' % (tag, row, k))
    k1 = typed('%s%da' % (row.lower(), k), 'as left:')
    out = {'left': a, 'key': k1}
    if a != 'whole window' or not k1:
        kb.key('down:ctrl', 'down:super', 'd', 'up:super', 'up:ctrl'); time.sleep(2.5); kb.key('down:ctrl', 'down:super', 'd', 'up:super', 'up:ctrl'); time.sleep(2.5)
        out['after-showdesktop-twice'] = rd(w, 'repair 1, show desktop twice')
        kb.key('down:alt', 'tab', 'up:alt'); time.sleep(2.5); out['after-alt-tab'] = rd(w, 'repair 2, Alt+Tab'); out['key2'] = typed('%s%db' % (row.lower(), k), 'after Alt+Tab:')
        if out['after-alt-tab'] != 'whole window':
            kb.key('down:ctrl', 'down:super', 'down', 'up:super', 'up:ctrl'); time.sleep(2.5); rd(w, 'repair 3, minimized'); kb.key('down:alt', 'tab', 'up:alt'); time.sleep(2.5)
            out['after-minimize-restore'] = rd(w, 'repair 3, brought back'); out['key3'] = typed('%s%dc' % (row.lower(), k), 'after minimize and back:')
    res[row].append(out)
    for p in sh('pidof xterm').split(): os.kill(int(p), 15)
    time.sleep(2)
for row in ('C', 'M', 'S'):
    for k in range(1, N + 1): run(row, k)
for row in ('C', 'M', 'S'):
    r = res[row]; print('%s row %s: left with a whole input shape %d of %d; key reached the terminal as left %d of %d; details %s' % (tag, row, sum(1 for x in r if x['left'] == 'whole window'), len(r), sum(1 for x in r if x['key']), len(r), [{a: b for a, b in x.items() if a not in ('left', 'key')} for x in r if len(x) > 2]), flush=True)
j = sh("journalctl -b --since '%s' --no-pager | grep -E 'Main process exited|Failed with result|dumped|segfault|invalid pointer' | sed 's/^.*mike-virtualbox //' | sed 's/\\[[0-9]*\\]//' | sort | uniq -c" % S0)
print('%s end %s; compiz pid %s; journal lines about processes that ended, since the start:\n%s' % (tag, sh('date -u +%T'), comp(), j))
