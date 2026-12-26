#!/usr/bin/python3
# c3.py TAG CASE [CASE...] - test machine, as mike, session unlocked (UNITY-20261226-002): the added cases. Each: open
# windows, hide them, end the shell, wait for the new one, read every window, then reach each terminal and type.
#  oS orderly restart, desktop shown   2S/2M the shell killed twice in a row   MS one minimized, then desktop shown
#  T dialog minimized with its parent  X maximized  F fullscreen  Y xeyes (own bounding shape), all three in S
#  RS/RM compiz --replace with the desktop shown / the window minimized
#  W a terminal on another workspace while the desktop is shown (two workspaces for the row, put back)
import subprocess, sys, time, os, re
sys.path.insert(0, '/home/mike/p4'); import kb
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def bg(c): subprocess.Popen(c, shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); time.sleep(2.5)
def find(inst):
    for l in sh('xwininfo -root -tree').splitlines():
        m = re.search(r'(0x[0-9a-f]+) .*\("%s" ' % inst, l)
        if m and 'x1+' not in l: return m.group(1)
def term(n, x=''): bg('xterm -name c3%s %s' % (n, x)); return find('c3' + n)
def rd(w):
    l = re.sub(r'\s+', ' ', sh('python3 /home/mike/p4/inshape.py ' + w))
    r = dict(whole='input: whole window' in l, hidden='HIDDEN' in l, view='IsViewable' in l, prop='property: absent' not in l, wm=sh("xprop -id %s WM_STATE | grep 'window state' | awk '{print $3}'" % w))
    r['line'] = l.split(' ', 2)[2]; r['active'] = int(sh('xprop -root _NET_ACTIVE_WINDOW').split()[-1], 16) == int(w, 16); return r
def good(r, shaped=False): return (r['whole'] or shaped) and r['view'] and not r['hidden'] and not r['prop'] and r['wm'] == 'Normal'
n = [0]
def typed():
    n[0] += 1; f = 'c3%d' % n[0]; sh('rm -f /tmp/' + f); kb.key('type:touch', 'space', 'slash', 'type:tmp', 'slash', 'type:' + f, 'enter'); time.sleep(0.8); ok = os.path.exists('/tmp/' + f); sh('rm -f /tmp/' + f); return ok
SD = ('down:ctrl', 'down:super', 'd', 'up:super', 'up:ctrl'); MIN = ('down:ctrl', 'down:super', 'down', 'up:super', 'up:ctrl')
def hide(k): kb.key(*k); time.sleep(2.5)
def kill():
    p = sh('pidof compiz'); os.kill(int(p), 9); time.sleep(12); return '%s->%s' % (p, sh('pidof compiz'))
def replace():   # compiz --replace started from the session, as a user would; the unit's own shell comes back at the end
    p = sh('pidof compiz'); subprocess.Popen(['/usr/bin/compiz', '--replace'], stdin=subprocess.DEVNULL, stdout=open('/home/mike/p4/compiz-replace.log', 'w'), stderr=subprocess.STDOUT, start_new_session=True); time.sleep(13)
    return '%s->%s; unit %s' % (p, sh('pidof compiz'), sh('systemctl --user is-active unity7.service'))
def reach(w):   # Alt+Tab until it is active, up to 3 times (Alt held, k presses)
    for k in (0, 1, 2, 3):
        if rd(w)['active']: return k
        kb.key('down:alt', *(['tab', 'sleep:0.2'] * k or ['sleep:0.1']), 'up:alt') if k else None; time.sleep(1.2)
    return rd(w)['active'] and 3
P = 'org.compiz.core:/org/compiz/profiles/unity/plugins/core/ hsize'
def wsp(d): kb.key('down:ctrl', 'down:alt', d, 'up:alt', 'up:ctrl'); time.sleep(2)
DLG = 'python3 /home/mike/p4/c3dlg.py'
print('%s unity %s library %s %s' % (sys.argv[1], sh("dpkg-query -W -f '${Version}' unity"), sh('sha256sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so')[:16], sh('date -u +%T')))
for c in sys.argv[2:]:
    ws = {}; how = ''
    if c == 'W': sh('gsettings set %s 2' % P); time.sleep(2); wsp('right'); ws['other-ws'] = term('o'); wsp('left')
    if c == 'T':
        bg(DLG); ids = [l.split()[0] for l in sh('python3 /home/mike/p4/inshape.py').splitlines() if 'c3dlg' in l.lower()]
        for i in ids: ws['dialog' if 'c3dialog' in sh('xprop -id %s WM_NAME' % i) else 'parent'] = i
    elif c == 'X': ws['max'] = term('x', '-maximized')
    elif c == 'F': ws['full'] = term('f', '-fullscreen')
    elif c == 'Y': bg('xeyes -name c3eyes'); ws['eyes'] = find('c3eyes')
    else: ws['term'] = term('t')
    if c == 'MS': hide(MIN); ws['second'] = term('u')
    if c == 'T': sh("kill -USR1 $(ps -eo pid,args | awk '/[c]3dlg/ && $2 ~ /python3$/ {print $1}')"); time.sleep(2.5)
    else: hide(MIN if c in ('2M', 'RM') else SD)
    print(' case %s' % c); [print('    hidden  %-9s %s | %s' % (k, rd(w)['line'][:150], rd(w)['wm'])) for k, w in ws.items()]
    if c == 'oS': p = sh('pidof compiz'); sh('systemctl --user restart unity7.service'); time.sleep(12); how = p + '->' + sh('pidof compiz')
    elif c in ('RS', 'RM'): how = replace()
    else: how = kill()
    if c[0] == '2': how += ' ' + kill()
    print('    shell %s' % how)
    for k, w in ws.items():
        r = rd(w); print('    after   %-9s %s | %s | %s' % (k, r['line'][:150], r['wm'], 'OK' if good(r, k == 'eyes') else 'NOT OK'))
    for k, w in ws.items():
        if k in ('parent', 'dialog', 'eyes', 'other-ws'): continue
        a = reach(w); print('    reached %-9s with %s switcher press(es); typed command ran: %s' % (k, a, typed()), flush=True)
    if c == 'W':
        wsp('right'); a = reach(ws['other-ws']); print('    on the other workspace: reached %s, typed command ran: %s' % (a, typed())); wsp('left'); 
    for q in sh('pidof xterm xeyes').split() + sh("ps -eo pid,args | awk '/[c]3dlg/ && $2 ~ /python3$/ {print $1}'").split(): os.kill(int(q), 15)
    time.sleep(1.5)
    if c[0] == 'R':
        q = sh('pidof compiz'); os.kill(int(q), 15); time.sleep(3); sh('systemctl --user start unity7.service'); time.sleep(10); print('    unit started again: %s, compiz %s' % (sh('systemctl --user is-active unity7.service'), sh('pidof compiz')))
    if c == 'W': sh('gsettings reset %s' % P); print('    hsize ' + sh('gsettings get %s' % P))
print('end %s; left hidden or empty: %s' % (sh('date -u +%T'), sh("python3 /home/mike/p4/inshape.py | grep -c 'EMPTY\\|HIDDEN'")))
