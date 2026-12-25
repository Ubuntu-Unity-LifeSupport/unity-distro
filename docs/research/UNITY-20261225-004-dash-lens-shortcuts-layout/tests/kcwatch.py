#!/usr/bin/python3
# kcwatch.py MODE SECONDS - test machine, as mike (UNITY-20261225-004), a passive X client: what does Xlib answer for
# the key code of "a" (XKeysymToKeycode) and for the first symbol of key 38 (XkbKeycodeToKeysym group 0) while the
# layout is being switched? It reads its events every 20 ms and prints a line whenever one of the answers changes.
#   MODE none:    never refreshes the mapping (compiz refreshes only its modifier table on MappingNotify)
#   MODE refresh: calls XRefreshKeyboardMapping on every MappingNotify
#   MODE xkbsel:  like none, but selects XKB's NewKeyboardNotify and MapNotify first
import ctypes, sys, time, os
os.environ.setdefault('DISPLAY', ':0'); os.environ.setdefault('XAUTHORITY', '/home/mike/.Xauthority')
mode = sys.argv[1]; secs = float(sys.argv[2])
X = ctypes.CDLL('libX11.so.6'); X.XOpenDisplay.restype = ctypes.c_void_p
X.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]; X.XKeysymToKeycode.restype = ctypes.c_ubyte
X.XkbKeycodeToKeysym.argtypes = [ctypes.c_void_p, ctypes.c_ubyte, ctypes.c_uint, ctypes.c_uint]; X.XkbKeycodeToKeysym.restype = ctypes.c_ulong
X.XPending.argtypes = [ctypes.c_void_p]; X.XNextEvent.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
X.XRefreshKeyboardMapping.argtypes = [ctypes.c_void_p]
d = X.XOpenDisplay(None)
if mode == 'xkbsel':
    X.XkbSelectEvents.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_ulong, ctypes.c_ulong]
    X.XkbSelectEvents(d, 0x100, (1 << 0) | (1 << 1), (1 << 0) | (1 << 1))
ev = ctypes.create_string_buffer(192); t0 = time.time(); last = None; nmap = nother = 0
print('%s: start' % mode, flush=True)
while time.time() - t0 < secs:
    while X.XPending(d):
        X.XNextEvent(d, ev); typ = ctypes.c_int.from_buffer(ev).value
        if typ == 34:
            nmap += 1
            if mode == 'refresh': X.XRefreshKeyboardMapping(ev)
        else: nother += 1
    cur = (X.XKeysymToKeycode(d, ord('a')), X.XkbKeycodeToKeysym(d, 38, 0, 0))
    if cur != last:
        print('%s: %8.3f s  code of "a" = %d, first symbol of key 38 = 0x%x  (MappingNotify so far %d, other events %d)' % (mode, time.time() - t0, cur[0], cur[1], nmap, nother), flush=True); last = cur
    time.sleep(0.02)
print('%s: end; MappingNotify %d, other events %d' % (mode, nmap, nother))
