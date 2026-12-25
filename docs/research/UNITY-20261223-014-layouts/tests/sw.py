#!/usr/bin/python3
# sw.py TAG VALUE K1 [K2] - test machine, as mike, session unlocked (UNITY-20261223-014, part 2): layout switching with
# the key the settings panel would write as VALUE into org.gnome.desktop.wm.keybindings switch-input-source
# (for example "<Primary>Shift_L" with K1=ctrl K2=shift). Keys by position on a uinput keyboard.
# Rows: does it switch, on press or on release, in both orders of the two keys; do shortcuts that contain the same
# modifiers still work (terminal: K1+K2+N new window, K1+K2+V paste; editor: Ctrl+Shift+S, Ctrl+Shift+Z) and do they
# switch the layout as a side effect; what the keyboard indicator shows; Caps Lock state.
import os, subprocess, sys, time
sys.path.insert(0, '/home/mike/p14'); import kb
tag, value, k1 = sys.argv[1:4]; k2 = sys.argv[4] if len(sys.argv) > 4 else None
ENV = dict(os.environ); ENV.update(l.split('=', 1) for l in open('/home/mike/p14/session-env.txt').read().split('\n') if '=' in l)
def g(): return kb.group()[1]
def caps(): return subprocess.run('xset q | grep -o "Caps Lock: *[a-z]*"', shell=True, capture_output=True, text=True).stdout.split()[-1]
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
subprocess.run(['gsettings', 'set', 'org.gnome.desktop.wm.keybindings', 'switch-input-source', "['%s', 'XF86Keyboard']" % value]); time.sleep(2)
print('== %s: switch-input-source = %s; layout %s, caps %s' % (tag, subprocess.run(['gsettings', 'get', 'org.gnome.desktop.wm.keybindings', 'switch-input-source'], capture_output=True, text=True).stdout.strip(), g(), caps()))
def held(first, second):
    a = g(); kb.key('down:' + first, 'sleep:0.15'); b0 = g()
    if second: kb.key('down:' + second, 'sleep:0.5'); b = g(); kb.key('up:' + second, 'sleep:0.5'); c = g(); kb.key('up:' + first, 'sleep:0.8')
    else: time.sleep(0.5); b = g(); kb.key('up:' + first, 'sleep:0.8'); c = b
    d = g(); return 'before %s | first key down %s | both down %s | second released %s | both released %s' % (a, b0, b, c, d)
print('  %s then %s:  %s' % (k1, k2, held(k1, k2)))
if k2: print('  %s then %s:  %s' % (k2, k1, held(k2, k1)))
n = 0; a = g()
for i in range(6):
    b = g(); kb.key(*( [k1 + '+' + k2] if k2 else [k1])); time.sleep(0.9); n += (g() != b)
print('  six presses 0.9 s apart: %d switches; layout %s -> %s; caps %s' % (n, a, g(), caps()))
kb.shot('%s-indicator' % tag)
if k2 and k1 == 'ctrl':
    # shortcuts that contain the two modifiers
    kb.key('ctrl+alt+t'); time.sleep(3.5); print('  terminal opened with Ctrl+Alt+T; active window:', ([w for w in kb.wins() if w.startswith('*')] or ['none'])[0])
    for lay_try in range(2):
        a = g(); c0 = len(clients()); kb.key('%s+%s+n' % (k1, k2)); time.sleep(2.5); c1 = len(clients())
        print('  terminal %s+%s+N with %s: windows %d -> %d; layout after %s' % (k1, k2, a, c0, c1, g()))
        try: os.unlink('/home/mike/p14/paste-proof')
        except OSError: pass
        a = g(); kb.setclip('touch /home/mike/p14/paste-proof'); kb.key('%s+%s+v' % (k1, k2), 'sleep:0.5', 'enter'); time.sleep(1)
        print('  terminal %s+%s+V with %s: pasted command ran %s; layout after %s' % (k1, k2, a, os.path.exists('/home/mike/p14/paste-proof'), g()))
        a = g(); kb.key('down:' + k1, 'sleep:0.1', 'down:' + k2, 'sleep:0.6', 'n', 'sleep:0.2', 'up:' + k2, 'up:' + k1); time.sleep(2.5)
        print('  the same, modifiers held 0.6 s before N: windows now %d; layout %s -> %s' % (len(clients()), a, g()))
        if g() == 'us': kb.key(k1 + '+' + k2); time.sleep(1)
    for x in subprocess.run(['pidof', 'gnome-terminal-server'], capture_output=True, text=True).stdout.split(): os.kill(int(x), 15)
    time.sleep(1)
if caps() == 'on': kb.key('capslock'); time.sleep(0.5); print('  caps lock was on; after one more press: caps %s layout %s' % (caps(), g()))
subprocess.run(['gsettings', 'set', 'org.gnome.desktop.wm.keybindings', 'switch-input-source', "['<Super>space', 'XF86Keyboard']"]); time.sleep(1.5)
for i in range(3):
    if g() == 'us': break
    kb.key('super+space'); time.sleep(1)
print('  restored Super+Space; layout %s caps %s' % (g(), caps()))
