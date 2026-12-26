#!/usr/bin/python3
# inshape.py [WINDOW-ID ...] - test machine, as mike (UNITY-20261226-002): a passive read of each client window's
# input shape (XShapeGetRectangles, ShapeInput) and bounding shape, its geometry, state, and whether it carries the
# property _UNITY_SAVED_WINDOW_SHAPE. Without arguments: every window of _NET_CLIENT_LIST. Reads only.
import ctypes, subprocess, sys, re
X = ctypes.CDLL('libX11.so.6'); E = ctypes.CDLL('libXext.so.6')
class R(ctypes.Structure): _fields_ = [('x', ctypes.c_short), ('y', ctypes.c_short), ('w', ctypes.c_ushort), ('h', ctypes.c_ushort)]
X.XOpenDisplay.restype = ctypes.c_void_p; E.XShapeGetRectangles.restype = ctypes.POINTER(R)
E.XShapeGetRectangles.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int)]
X.XFree.argtypes = [ctypes.c_void_p]
d = X.XOpenDisplay(None)
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def rects(w, kind):
    n = ctypes.c_int(0); o = ctypes.c_int(0); p = E.XShapeGetRectangles(d, w, kind, ctypes.byref(n), ctypes.byref(o))
    r = [(p[i].x, p[i].y, p[i].w, p[i].h) for i in range(n.value)] if p else []
    if p: X.XFree(p)
    return r
def one(w):
    i = sh('xwininfo -id 0x%x 2>/dev/null' % w); g = re.search(r'-geometry (\S+)', i); wd = re.search(r'Width: (\d+)', i); ht = re.search(r'Height: (\d+)', i); ms = re.search(r'Map State: (\S+)', i)
    p = sh('xprop -id 0x%x WM_CLASS _NET_WM_STATE _UNITY_SAVED_WINDOW_SHAPE 2>/dev/null' % w)
    cl = re.search(r'WM_CLASS\(STRING\) = "[^"]*", "([^"]*)"', p); st = re.search(r'_NET_WM_STATE\(ATOM\) = (.*)', p); sv = re.search(r'_UNITY_SAVED_WINDOW_SHAPE\(CARDINAL\) = (.*)', p)
    inp = rects(w, 2); bnd = rects(w, 0); W = int(wd.group(1)) if wd else -1; H = int(ht.group(1)) if ht else -1
    if inp is None or len(inp) == 0: kind = 'EMPTY (no input at all)'
    elif len(inp) == 1 and inp[0][0] <= 0 and inp[0][1] <= 0 and inp[0][2] >= W and inp[0][3] >= H: kind = 'whole window'
    else: kind = 'custom %d rect(s) %s' % (len(inp), inp[:4])
    print('0x%x %-22s %dx%d %-11s input: %s; bounding rects %s; state [%s]; saved-shape property: %s' % (w, cl.group(1) if cl else '?', W, H, ms.group(1) if ms else '?', kind, len(bnd) if bnd is not None else '?', (st.group(1).replace('_NET_WM_STATE_', '') if st else ''), sv.group(1)[:40] if sv else 'absent'))
ws = [int(a, 16) for a in sys.argv[1:]] or [int(x, 16) for x in sh("xprop -root _NET_CLIENT_LIST | sed 's/.*# //; s/,//g'").split()]
for w in ws: one(w)
