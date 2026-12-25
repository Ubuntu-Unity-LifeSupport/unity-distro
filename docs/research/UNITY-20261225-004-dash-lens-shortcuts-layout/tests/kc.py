#!/usr/bin/python3
# kc.py - test machine, as mike, session open (UNITY-20261225-004), settings changed and restored: which key code does
# X return for the lens letters (XKeysymToKeycode, the call the launcher uses and the proposed helper would use), under
# different lists of input sources and different active ones? Evdev key codes + 8: 38 = the key at the US position A,
# 24 = US position Q, 58 = US position M, 47 = US position semicolon (azerty's M), 41 = F.
import ctypes, subprocess, time, os
os.environ.setdefault('DISPLAY', ':0'); os.environ.setdefault('XAUTHORITY', '/home/mike/.Xauthority')
os.environ.setdefault('DBUS_SESSION_BUS_ADDRESS', 'unix:path=/run/user/1000/bus'); os.environ['XDG_CURRENT_DESKTOP'] = 'Unity:Unity7:ubuntu'
S = 'org.gnome.desktop.input-sources'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
def codes():
    X = ctypes.CDLL('libX11.so.6'); X.XOpenDisplay.restype = ctypes.c_void_p; X.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
    X.XKeysymToKeycode.restype = ctypes.c_ubyte
    d = X.XOpenDisplay(None)
    if not d: return 'no display'
    r = ' '.join('%s=%d' % (c, X.XKeysymToKeycode(d, ord(c))) for c in 'afmcvqt1'); X.XCloseDisplay(ctypes.c_void_p(d)); return r
def lay(): return [l.split()[1] for l in subprocess.run(['setxkbmap', '-query'], capture_output=True, text=True).stdout.splitlines() if l.startswith('layout')][0]
K = gs('get', S, 'sources')
print('unity %s; sources before %s' % (subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout, K))
for src, cur in (("us", 0), ("us,ru", 0), ("us,ru", 1), ("ru,us", 0), ("ru", 0), ("fr", 0), ("fr,us", 0), ("us,fr", 1), ("us,fr", 0),
                 ("ru,fr,us", 0), ("ru,us,fr", 0), ("us,fr,ru", 2), ("fr,us,ru", 2), ("de", 0), ("gr", 0)):
    gs('set', S, 'sources', '[' + ', '.join("('xkb', '%s')" % x for x in src.split(',')) + ']'); time.sleep(1.2); gs('set', S, 'current', str(cur)); time.sleep(2.2)
    print('  sources %-9s active %-2s X list %-9s key codes: %s' % (src, src.split(',')[cur], lay(), codes()), flush=True)
gs('set', S, 'sources', K); gs('set', S, 'current', '0'); time.sleep(2)
print('  restored: %s; X list %s' % (gs('get', S, 'sources'), lay()))
