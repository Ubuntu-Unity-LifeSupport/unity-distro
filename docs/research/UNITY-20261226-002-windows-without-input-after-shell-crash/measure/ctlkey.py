#!/usr/bin/python3
# ctlkey.py TAG N [noshot] - test machine, as mike (UNITY-20261226-002): the control row alone, for the one typed command
# that did not run (kill-a2, C run 1). N times: a terminal open and focused, the shell killed, 10 s, a screenshot (as in
# killrows.py), a command typed. If it did not run: the X input focus, the keyboard group and locks, a picture at once,
# then the command typed again without touching anything else.
import ctypes, subprocess, sys, time, os
sys.path.insert(0, '/home/mike/p4'); import kb
tag, N, shot = sys.argv[1], int(sys.argv[2]), len(sys.argv) < 4
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
X = ctypes.CDLL('libX11.so.6'); X.XOpenDisplay.restype = ctypes.c_void_p; d = ctypes.c_void_p(X.XOpenDisplay(None))
def focus():
    w, r = ctypes.c_ulong(0), ctypes.c_int(0); X.XGetInputFocus(d, ctypes.byref(w), ctypes.byref(r)); b = ctypes.create_string_buffer(64); X.XkbGetState(d, 0x100, b)
    return 'focus 0x%x active %s xkb state %s' % (w.value, sh('xprop -root _NET_ACTIVE_WINDOW').split()[-1], b.raw[:12].hex())
def typed(f):
    kb.key('type:touch', 'space', 'slash', 'type:tmp', 'slash', 'type:' + f, 'enter'); time.sleep(1.2); r = os.path.exists('/tmp/' + f); sh('rm -f /tmp/' + f); return r
print('%s library %s %s' % (tag, sh('sha256sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so')[:16], sh('date -u +%T')), flush=True); ok = 0
for k in range(1, N + 1):
    subprocess.Popen('xterm', stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); time.sleep(2.5)
    w = [l.split()[0] for l in sh('python3 /home/mike/p4/inshape.py').splitlines() if ' XTerm ' in l][0]
    os.kill(int(sh('pidof compiz')), 9); time.sleep(11); f0 = focus()
    if shot: kb.shot('%s-%d' % (tag, k))
    r = typed('ck%d' % k); ok += r; print('  run %d window %s before typing: %s; command ran: %s' % (k, w, f0, 'yes' if r else 'NO'), flush=True)
    if not r:
        print('    now: %s' % focus()); kb.shot('%s-%d-miss' % (tag, k)); print('    typed again: %s' % ('yes' if typed('cr%d' % k) else 'NO'), flush=True)
    for p in sh('pidof xterm').split(): os.kill(int(p), 15)
    time.sleep(1)
print('%s: %d of %d' % (tag, ok, N))
