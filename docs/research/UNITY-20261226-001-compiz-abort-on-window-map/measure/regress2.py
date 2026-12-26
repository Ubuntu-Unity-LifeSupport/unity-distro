#!/usr/bin/python3
# regress2.py TAG - test machine, as mike, session unlocked (UNITY-20261226-001): three rows with what is installed.
# (s) a shaded window (compiz's own key, Control+Alt+S as bound) and a window started minimized, then compiz
# restarted; a key typed afterwards reaches the focused window. (w) two workspaces for the row (hsize 2, put back to
# the value found): a window moved to the other workspace and back with the standard keys. (h) an editor's replace
# dialog closed and opened again: is it the same window mapped again.
import subprocess, sys, time, os
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; n = 0; P = 'org.compiz.core:/org/compiz/profiles/unity/plugins/core/'
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def bg(c): subprocess.Popen(c, shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
def wl():
    o = []
    for w in sh("xprop -root _NET_CLIENT_LIST | sed 's/.*# //; s/,//g'").split():
        nm = sh("xprop -id %s WM_NAME 2>/dev/null | cut -d'\"' -f2" % w); cl = sh("xprop -id %s WM_CLASS 2>/dev/null | cut -d'\"' -f4" % w)
        st = sh("xprop -id %s _NET_WM_STATE 2>/dev/null | sed 's/.*= //; s/_NET_WM_STATE_//g'" % w)
        if cl not in ('Nemo-desktop', '') and 'unity' not in cl.lower() or cl == 'Unity-control-center': o.append('%s %s "%s" [%s]' % (w, cl, nm[:30], st))
    return o
def step(name, wait=2.0):
    global n
    n += 1; time.sleep(wait); kb.shot('%s-%02d-%s' % (tag, n, name))
    print('%02d %-30s compiz %s; active %s; viewport %s' % (n, name, sh('pidof compiz'), sh("xprop -root _NET_ACTIVE_WINDOW | sed 's/.*# //'"), sh("xprop -root _NET_DESKTOP_VIEWPORT | sed 's/.*= //'")), flush=True)
    for l in wl(): print('     ' + l, flush=True)
S = time.strftime('%Y-%m-%d %H:%M:%S')
print('%s unity %s compiz %s; start %s; shade key %s; hsize %s' % (tag, sh("dpkg-query -W -f '${Version}' unity"), sh("dpkg-query -W -f '${Version}' compiz-core"), sh('date -u +%T'), sh('gsettings get %s toggle-window-shaded-key' % P), sh('gsettings get %s hsize' % P)), flush=True)
kb.key('esc'); bg('xterm -T shade-me -geometry 60x12+300+200'); step('xterm-open', 3)
kb.key('down:ctrl', 'down:alt', 's', 'up:alt', 'up:ctrl'); step('shaded', 2)
bg('xterm -iconic -T started-minimized'); step('second-started-minimized', 3)
sh('systemctl --user restart unity7.service'); step('compiz-restarted', 12)
try: os.remove('/tmp/regress-focus')
except OSError: pass
bg('xterm -T typed-into -geometry 60x12+500+400'); time.sleep(3); kb.key('type:touch', 'space', 'slash', 'type:tmp', 'slash', 'type:regress', 'minus', 'type:focus', 'enter'); step('typed-after-restart', 2)
print('     key typed after the restart reached the focused window: %s' % os.path.exists('/tmp/regress-focus'), flush=True)
kb.key('type:exit', 'enter'); time.sleep(1)
kb.key('down:alt', 'tab', 'up:alt'); step('alt-tab', 2)
for p in sh('pidof xterm').split(): os.kill(int(p), 15)
step('xterms-closed', 2)
h0 = sh('gsettings get %s hsize' % P); sh('gsettings set %s hsize 2' % P); time.sleep(4)
bg('xterm -T move-me -geometry 60x12+300+200'); step('two-workspaces-xterm', 3)
kb.key('down:ctrl', 'down:alt', 'down:shift', 'right', 'up:shift', 'up:alt', 'up:ctrl'); step('window-moved-right', 3)
kb.key('down:ctrl', 'down:alt', 'down:shift', 'left', 'up:shift', 'up:alt', 'up:ctrl'); step('window-moved-back', 3)
for p in sh('pidof xterm').split(): os.kill(int(p), 15)
time.sleep(1); sh('gsettings set %s hsize %s' % (P, h0)); time.sleep(3); print('     hsize put back: %s' % sh('gsettings get %s hsize' % P), flush=True)
bg('pluma'); step('editor-open', 6)
kb.key('down:ctrl', 'h', 'up:ctrl'); step('replace-dialog-1', 2)
kb.key('esc'); step('replace-dialog-closed', 1.5)
kb.key('down:ctrl', 'h', 'up:ctrl'); step('replace-dialog-2', 2)
kb.key('esc'); time.sleep(1)
for p in sh('pidof pluma').split(): os.kill(int(p), 15)
step('editor-closed', 2)
print('%s end %s; abort lines in the journal: %s; dumps: %s' % (tag, sh('date -u +%T'), sh("journalctl -b --since '%s' --no-pager | grep -c 'invalid pointer'" % S), sh("journalctl -b --since '%s' --no-pager | grep -c 'unity7.service: Main process exited, code=dumped'" % S)))
