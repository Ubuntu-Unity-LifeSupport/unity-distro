#!/usr/bin/python3
# keephid.py TAG - test machine, as mike (UNITY-20261226-002): windows that are rightly hidden stay so.
#  A desktop shown, then a NEW window opened: the old one stays hidden, the new one works; show desktop again.
#  B across a kill of the shell: a shaded window, one started -iconic, one on another workspace, a plain one.
import subprocess, sys, time, os, re
sys.path.insert(0, '/home/mike/p4'); import kb
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def term(name, extra=''):
    subprocess.Popen('xterm -name kh%s %s' % (name, extra), shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); time.sleep(2.5)
    for l in sh('xwininfo -root -tree').splitlines():
        m = re.search(r'(0x[0-9a-f]+) .*\("kh%s" ' % name, l)
        if m: return m.group(1)
def read(n, w):
    l = re.sub(r'\s+', ' ', sh('python3 /home/mike/p4/inshape.py %s' % w)).split(' ', 2)[2]
    print('    %-9s %s | WM_STATE %s | %s' % (n, l, sh("xprop -id %s WM_STATE | grep 'window state' | awk '{print $3}'" % w), re.search(r'Absolute upper-left X: +(-?\d+)', sh('xwininfo -id ' + w)).group(0).split()[-1]), flush=True)
def typed(f):
    sh('rm -f /tmp/' + f); kb.key('type:touch', 'space', 'slash', 'type:tmp', 'slash', 'type:' + f, 'enter'); time.sleep(0.8); r = os.path.exists('/tmp/' + f); sh('rm -f /tmp/' + f); return r
def killx():
    for p in sh('pidof xterm').split(): os.kill(int(p), 15)
    time.sleep(1.5)
SD = ('down:ctrl', 'down:super', 'd', 'up:super', 'up:ctrl')
print('%s library %s %s' % (sys.argv[1], sh('sha256sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so')[:16], sh('date -u +%T')))
print('  A'); a = term('old'); kb.key(*SD); time.sleep(2.5); print('   desktop shown'); read('old', a)
b = term('new'); print('   new window opened'); read('old', a); read('new', b); print('    typed into the new window: %s' % typed('kha'))
kb.key(*SD); time.sleep(2.5); print('   show desktop pressed again'); read('old', a); read('new', b); killx()
P = 'org.compiz.core:/org/compiz/profiles/unity/plugins/core/ hsize'
print('  B'); sh('gsettings set %s 2' % P); time.sleep(2)
s = term('shaded'); kb.key('down:ctrl', 'down:alt', 's', 'up:alt', 'up:ctrl'); time.sleep(1.5)
kb.key('down:ctrl', 'down:alt', 'right', 'up:alt', 'up:ctrl'); time.sleep(2); o = term('other'); kb.key('down:ctrl', 'down:alt', 'left', 'up:alt', 'up:ctrl'); time.sleep(2)
i = term('iconic', '-iconic'); p = term('plain')
ws = (('shaded', s), ('iconic', i), ('other-ws', o), ('plain', p))
print('   before'); [read(*x) for x in ws]
q = sh('pidof compiz'); os.kill(int(q), 9); time.sleep(12); print('   after the kill (%s -> %s)' % (q, sh('pidof compiz'))); [read(*x) for x in ws]; print('    typed into the plain window: %s' % typed('khb')); killx()
sh('gsettings reset %s' % P); print('   hsize ' + sh('gsettings get %s' % P))
