#!/usr/bin/python3
# lockmod.py caps|num on|off - test machine, as mike: latch CapsLock (Lock, mask 2) or NumLock (Mod2, mask 0x10) on or
# off with XkbLockModifiers, an ordinary client request, and print the indicator state.
import ctypes, os, subprocess, sys
os.environ.setdefault('DISPLAY', ':0'); os.environ.setdefault('XAUTHORITY', '/home/mike/.Xauthority')
X = ctypes.CDLL('libX11.so.6'); X.XOpenDisplay.restype = ctypes.c_void_p
X.XkbLockModifiers.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_uint, ctypes.c_uint]; X.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
d = X.XOpenDisplay(None); m = 2 if sys.argv[1] == 'caps' else 0x10
X.XkbLockModifiers(d, 0x100, m, m if sys.argv[2] == 'on' else 0); X.XSync(d, 0)
print(subprocess.run('xset q | grep -i "caps lock"', shell=True, capture_output=True, text=True).stdout.strip())
