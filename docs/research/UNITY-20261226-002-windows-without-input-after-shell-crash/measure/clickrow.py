#!/usr/bin/python3
# clickrow.py TAG CASE [CASE...] - test machine, as mike (UNITY-20261226-002): a real click (mouse.py) on a window after
# the shell was killed. Cases: C nothing hidden, the desktop made active first; S desktop shown; M minimized; YS xeyes with the
# desktop shown (its own bounding shape); YN xeyes, no kill at all. Reads the input shape of the client and of every window above it up to the
# root; clicks in the middle of the client; is it active, does a typed command run (terminal); then clicks the frame's
# close button; is the window gone.
import ctypes, subprocess, sys, time, os, re
sys.path.insert(0, '/home/mike/p4'); import kb
X = ctypes.CDLL('libX11.so.6'); E = ctypes.CDLL('libXext.so.6'); X.XOpenDisplay.restype = ctypes.c_void_p; d = ctypes.c_void_p(X.XOpenDisplay(None))
class R(ctypes.Structure): _fields_ = [('x', ctypes.c_short), ('y', ctypes.c_short), ('w', ctypes.c_ushort), ('h', ctypes.c_ushort)]
E.XShapeGetRectangles.restype = ctypes.POINTER(R); E.XShapeGetRectangles.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p]
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def rects(w):
    n, o = ctypes.c_int(0), ctypes.c_int(0); p = E.XShapeGetRectangles(d, w, 2, ctypes.byref(n), ctypes.byref(o))
    return [(p[i].x, p[i].y, p[i].w, p[i].h) for i in range(n.value)]
def chain(w):
    out = []; c = int(w, 16)
    while True:
        r = rects(c); out.append('0x%x input %s' % (c, ('%d rects' % len(r) if len(r) > 3 else r) if r else 'EMPTY'))
        root, par, ch, n = ctypes.c_ulong(), ctypes.c_ulong(), ctypes.c_void_p(), ctypes.c_uint()
        if not X.XQueryTree(d, ctypes.c_ulong(c), ctypes.byref(root), ctypes.byref(par), ctypes.byref(ch), ctypes.byref(n)) or par.value in (0, root.value): return ' <- '.join(out)
        c = par.value
def geo(w):
    i = sh('xwininfo -id ' + w); g = lambda k: int(re.search(k + r':\s+(-?\d+)', i).group(1)); return g('Absolute upper-left X'), g('Absolute upper-left Y'), g('Width'), g('Height')
def click(x, y): sh('sudo python3 /home/mike/p4/mouse.py %d %d' % (x, y)); time.sleep(0.8)
def act(w): return int(sh('xprop -root _NET_ACTIVE_WINDOW').split()[-1], 16) == int(w, 16)
def typed(f):
    kb.key('type:touch', 'space', 'slash', 'type:tmp', 'slash', 'type:' + f, 'enter'); time.sleep(1); r = os.path.exists('/tmp/' + f); sh('rm -f /tmp/' + f); return r
MIN = ('down:ctrl', 'down:super', 'down', 'up:super', 'up:ctrl'); SD = ('down:ctrl', 'down:super', 'd', 'up:super', 'up:ctrl')
print('%s library %s %s' % (sys.argv[1], sh('sha256sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so')[:16], sh('date -u +%T')))
for c in sys.argv[2:]:
    prog, cls = ('xeyes -geometry 300x200+500+300', 'XEyes') if c[0] == 'Y' else ('xterm', 'XTerm')
    subprocess.Popen(prog.split(), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); time.sleep(3)
    w = [l.split()[0] for l in sh('python3 /home/mike/p4/inshape.py').splitlines() if ' %s ' % cls in l][0]
    print(' case %s: open: %s' % (c, chain(w)))
    if c in ('C', 'YN'): click(1000, 700)
    else:
        kb.key(*(MIN if c == 'M' else SD)); time.sleep(2.5); print('   hidden: %s' % chain(w))
    print('   active before the kill: %s' % act(w)); c == 'YN' or (os.kill(int(sh('pidof compiz')), 9), time.sleep(12))
    x, y, W, H = geo(w); print('   after the kill: %s; active %s; at %d,%d %dx%d' % (chain(w), act(w), x, y, W, H))
    cx, cy = (x + W // 4, y + H // 2) if c[0] == 'Y' else (x + W // 2, y + H // 2)
    click(cx, cy); print('   after a click at %d,%d: active %s%s' % (cx, cy, act(w), '' if c[0] == 'Y' else '; typed command ran: %s' % typed('cl')))
    click(x + 19, y - 16); time.sleep(1); print('   after a click on the close button at %d,%d: window %s' % (x + 19, y - 16, 'still there' if w in sh('python3 /home/mike/p4/inshape.py') else 'closed'), flush=True)
    for p in sh('pidof xterm xeyes').split(): os.kill(int(p), 15)
    time.sleep(1.5)
