#!/usr/bin/python3
# tracerow.py TAG ROW - test machine, as mike, session unlocked, rem.bt running (UNITY-20261226-002): one traced run of
# row S (desktop shown) or M (minimized): the shell killed, then the launcher shortcut of the window's icon twice.
# A mark line with the monotonic clock before each step, for reading the trace.
import subprocess, sys, time, os, re
sys.path.insert(0, '/home/mike/p4'); import kb
tag, row = sys.argv[1], sys.argv[2]
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def mark(s): print('%d MARK %s' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), s), flush=True)
def rd(w, what): mark('%s: %s' % (what, re.sub(r'\s+', ' ', sh('python3 /home/mike/p4/inshape.py %s' % w))[:200] + ' WM_STATE ' + sh("xprop -id %s WM_STATE | grep 'window state' | awk '{print $3}'" % w)))
subprocess.Popen('xterm -T tr-%s' % row, shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); time.sleep(3)
w = [l.split()[0] for l in sh('python3 /home/mike/p4/inshape.py').splitlines() if ' XTerm ' in l][0]; atom = sh("xprop -id %s _UNITY_SAVED_WINDOW_SHAPE >/dev/null; python3 -c \"import ctypes;X=ctypes.CDLL('libX11.so.6');X.XOpenDisplay.restype=ctypes.c_void_p;d=X.XOpenDisplay(None);print(X.XInternAtom(ctypes.c_void_p(d),b'_UNITY_SAVED_WINDOW_SHAPE',1))\"")
mark('window %s compiz %s; atom _UNITY_SAVED_WINDOW_SHAPE = %s' % (w, sh('pidof compiz'), atom)); rd(w, 'open')
mark('key: ' + ('show desktop' if row == 'S' else 'minimize'))
kb.key('down:ctrl', 'down:super', 'd' if row == 'S' else 'down', 'up:super', 'up:ctrl'); time.sleep(3); rd(w, 'hidden')
p0 = sh('pidof compiz'); mark('kill -KILL compiz %s' % p0); os.kill(int(p0), 9); time.sleep(13); mark('new compiz %s' % sh('pidof compiz')); rd(w, 'after the new shell started')
for k in (1, 2):
    mark('key: launcher shortcut Super+5, press %d' % k); kb.key('down:super', 'sleep:0.5', '5', 'sleep:0.1', 'up:super'); time.sleep(3.5); rd(w, 'after press %d' % k)
for p in sh('pidof xterm').split(): os.kill(int(p), 15)
time.sleep(2); mark('end')
