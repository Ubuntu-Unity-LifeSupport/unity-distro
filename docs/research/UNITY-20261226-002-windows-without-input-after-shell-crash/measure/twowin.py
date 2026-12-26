#!/usr/bin/python3
# twowin.py TAG - test machine, as mike (UNITY-20261226-002): case MS of c3.py with both windows used. A terminal
# minimized, a settings window opened, the desktop shown, the shell killed; then each window is reached by its own
# launcher icon or Alt+Tab, and the switcher is held open for a picture with the recovered terminal minimized again
# (is its preview still drawn).
import subprocess, sys, time, os, re
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def bg(c): subprocess.Popen(c, shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); time.sleep(3.5)
def wid(cls): return [l.split()[0] for l in sh('python3 /home/mike/p4/inshape.py').splitlines() if ' %s ' % cls in l][0]
def rd(what, w): print('  %-34s %s' % (what, re.sub(r'\s+', ' ', sh('python3 /home/mike/p4/inshape.py ' + w)).split(' ', 1)[1][:170]), flush=True)
def act(w): return int(sh('xprop -root _NET_ACTIVE_WINDOW').split()[-1], 16) == int(w, 16)
def typed(f):
    kb.key('type:touch', 'space', 'slash', 'type:tmp', 'slash', 'type:' + f, 'enter'); time.sleep(1); r = os.path.exists('/tmp/' + f); sh('rm -f /tmp/' + f); return r
MIN = ('down:ctrl', 'down:super', 'down', 'up:super', 'up:ctrl'); SD = ('down:ctrl', 'down:super', 'd', 'up:super', 'up:ctrl')
print('%s library %s %s' % (tag, sh('sha256sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so')[:16], sh('date -u +%T')))
bg('xterm'); t = wid('XTerm'); kb.key(*MIN); time.sleep(2); bg('pluma'); p = wid('Pluma'); kb.key(*SD); time.sleep(2.5); rd('terminal, minimized', t); rd('editor, desktop shown', p)
os.kill(int(sh('pidof compiz')), 9); time.sleep(12); rd('terminal, after the kill', t); rd('editor, after the kill', p)
for n in range(4):
    if act(p): break
    kb.key('down:alt', 'tab', 'up:alt'); time.sleep(1.5)
print('  editor active after %d Alt+Tab: %s' % (n, act(p)))
for n in range(4):
    if act(t): break
    kb.key('down:alt', 'tab', 'up:alt'); time.sleep(1.5)
print('  terminal active after %d more Alt+Tab: %s; typed command ran: %s' % (n, act(t), typed('tw')))
kb.key(*MIN); time.sleep(2.5); rd('terminal, minimized again', t)
s = subprocess.Popen(['bash', '-c', 'sleep 2; gnome-screenshot -f /home/mike/p4/%s-switcher.png' % tag]); kb.key('down:alt', 'tab', 'sleep:1.2', 'down', 'sleep:3', 'esc', 'up:alt'); s.wait(); time.sleep(1)
for q in sh('pidof xterm pluma').split(): os.kill(int(q), 15)
