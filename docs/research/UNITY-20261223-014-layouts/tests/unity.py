#!/usr/bin/python3
# unity.py LAYOUT TAG - test machine, as mike, session unlocked (UNITY-20261223-014, part 1): Unity's own shortcuts with
# LAYOUT active. Keys by position on a uinput keyboard; each step leaves a screenshot ~/p14/TAG-NN-name.png and a line
# with the active window. Steps are closed with Escape.
import os, subprocess, sys, time
sys.path.insert(0, '/home/mike/p14'); import kb
lay, tag = sys.argv[1], sys.argv[2]; n = 0
def to(l):
    for i in range(3):
        if kb.group()[1] == l: return True
        kb.key('super+space'); time.sleep(0.8)
    return kb.group()[1] == l
def act(): return ([w for w in kb.wins() if w.startswith('*')] or ['none'])[0]
def step(name, keys, wait=1.5, close=('esc',)):
    global n; n += 1
    if kb.group()[1] != lay: to(lay)
    kb.key(*keys); time.sleep(wait); f = '%s-%02d-%s' % (tag, n, name); kb.shot(f)
    print('  %02d %-28s keys %-30s layout %s active %s' % (n, name, ' '.join(keys), kb.group()[1], act()), flush=True)
    if close: kb.key(*close); time.sleep(0.8)
print('== Unity shortcuts with layout %s (%s)' % (lay, tag)); to(lay)
step('super-tap-dash', ['super'])
step('alt-tap-hud', ['alt'])
step('alt-f2-run', ['alt+f2'])
step('super-a-app-lens', ['super+a'])
step('super-f-files-lens', ['super+f'])
step('super-held-overlay', ['down:super', 'sleep:1.5'], wait=0.3, close=('up:super',))
step('super-w-spread', ['super+w'])
step('super-s-expo', ['super+s'])
step('alt-f1-launcher-quicklist', ['alt+f1', 'sleep:0.5', 'down', 'sleep:0.3', 'right'], close=('esc', 'esc'))
step('super-t-trash', ['super+t'], wait=3, close=None)
print('     windows:', [w for w in kb.wins() if 'unity-' not in w and 'Hud' not in w and 'Xdnd' not in w][:4]); kb.key('ctrl+w'); time.sleep(1)
step('ctrl-alt-t-terminal', ['ctrl+alt+t'], wait=3, close=None)
print('     windows:', [w for w in kb.wins() if 'unity-' not in w and 'Hud' not in w and 'Xdnd' not in w][:4])
# in the terminal: Ctrl+C interrupts, Ctrl+Shift+V pastes, Ctrl+Shift+N opens a window, Ctrl+D closes
to('us'); kb.key('type:sleep', 'space', 'type:321', 'enter'); time.sleep(1); to(lay)
s0 = subprocess.run(['pgrep', '-x', '-c', 'sleep'], capture_output=True, text=True).stdout.strip()
kb.key('ctrl+c'); time.sleep(0.8); s1 = subprocess.run(['pgrep', '-x', '-c', 'sleep'], capture_output=True, text=True).stdout.strip()
print('     terminal Ctrl+C: sleep processes %s -> %s' % (s0, s1))
try: os.unlink('/home/mike/p14/paste-proof')
except OSError: pass
kb.setclip('touch /home/mike/p14/paste-proof\n'); kb.key('ctrl+shift+v', 'sleep:0.5', 'enter'); time.sleep(1)
print('     terminal Ctrl+Shift+V: pasted command ran:', os.path.exists('/home/mike/p14/paste-proof'))
w0 = len(kb.wins()); kb.key('ctrl+shift+n'); time.sleep(2.5); w1 = len(kb.wins()); print('     terminal Ctrl+Shift+N: windows %d -> %d' % (w0, w1))
kb.key('ctrl+shift+t'); time.sleep(1.5); kb.shot('%s-term-tab' % tag)
kb.key('ctrl+d'); time.sleep(0.8); kb.key('ctrl+d'); time.sleep(0.8); kb.key('ctrl+d'); time.sleep(1)
print('     terminal Ctrl+D three times: windows now %d' % len(kb.wins()))
step('super-1-first-launcher-icon', ['super+1'], wait=6, close=None)
print('     windows:', [w for w in kb.wins() if 'unity-' not in w and 'Hud' not in w and 'Xdnd' not in w][:4])
to('us'); print('  done; layout', kb.group()[1])
