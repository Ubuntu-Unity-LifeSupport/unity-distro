#!/usr/bin/python3
# regress.py TAG - test machine, as mike, session unlocked (UNITY-20261226-001): ordinary window life with ordinary
# programs, one picture per step, the client list and compiz's pid after each step. No tracer.
import subprocess, sys, time, os
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; n = 0
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def bg(c): subprocess.Popen(c, shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
def step(name, wait=2.0):
    global n
    n += 1; time.sleep(wait); kb.shot('%s-%02d-%s' % (tag, n, name))
    print('%02d %-34s compiz %s; active %s; windows %s' % (n, name, sh('pidof compiz'), sh("xprop -id $(xprop -root _NET_ACTIVE_WINDOW | sed 's/.*# //') WM_CLASS 2>/dev/null | cut -d'\"' -f2"), clients()), flush=True)
def altf4(): kb.key('down:alt', 'f4', 'up:alt'); time.sleep(1.5)
S = time.strftime('%Y-%m-%d %H:%M:%S')
print('%s unity %s compiz %s; start %s' % (tag, sh("dpkg-query -W -f '${Version}' unity"), sh("dpkg-query -W -f '${Version}' compiz-core"), sh('date -u +%T')), flush=True)
kb.key('esc'); step('start')
bg('xterm'); step('xterm-open', 3); kb.key('type:exit', 'enter'); step('xterm-closed')
bg('gnome-terminal'); step('terminal-open', 4); kb.key('type:exit', 'enter'); step('terminal-closed')
bg('nemo /usr/share'); step('files-open', 4); altf4(); step('files-closed')
bg('zenity --info --text=regress'); step('dialog-open', 3); kb.key('enter'); step('dialog-closed')
bg('soffice --writer'); step('writer-open', 12); kb.key('f10'); step('writer-menu-open', 1.5); kb.key('down'); step('writer-menu-down', 1); kb.key('esc'); time.sleep(0.5); kb.key('esc'); step('writer-menu-closed', 1)
bg('notify-send regress "a notification bubble"'); step('bubble', 1.5)
kb.key('down:ctrl', 'down:super', 'down', 'up:super', 'up:ctrl'); step('writer-restored', 2)
kb.key('down:ctrl', 'down:super', 'down', 'up:super', 'up:ctrl'); step('writer-minimized', 2)
kb.key('down:alt', 'tab', 'up:alt'); step('alt-tab', 2)
kb.key('down:ctrl', 'down:super', 'up', 'up:super', 'up:ctrl'); step('maximised', 2)
bg('xterm -fullscreen'); step('fullscreen-xterm', 3); bg('zenity --info --text=over-fullscreen'); step('dialog-over-fullscreen', 3); kb.key('enter'); time.sleep(1); kb.key('type:exit', 'enter'); step('fullscreen-closed', 2)
bg('xterm -iconic -T started-minimized'); step('xterm-started-minimized', 3)
for i in range(10): bg('xmessage -timeout 1 short-lived'); time.sleep(1.6)
step('after-ten-short-lived-windows', 2)
sh('systemctl --user restart unity7.service'); step('compiz-restarted', 12)
kb.key('down:alt', 'tab', 'up:alt'); step('alt-tab-after-restart', 2)
for p in sh('pidof xterm').split(): os.kill(int(p), 15)
for p in sh('pidof soffice.bin').split(): os.kill(int(p), 15)
step('closed-all', 3)
print('%s end %s; abort lines in the journal: %s; dumps: %s' % (tag, sh('date -u +%T'), sh("journalctl -b --since '%s' --no-pager | grep -c 'invalid pointer'" % S), sh("journalctl -b --since '%s' --no-pager | grep -c 'unity7.service: Main process exited, code=dumped'" % S)))
