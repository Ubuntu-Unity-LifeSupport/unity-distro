# grab.py - is the keyboard held by another program now (the spread of windows holds it)? 1 yes, 0 no; lets go at once
import ctypes as C
x = C.CDLL('libX11.so.6'); x.XOpenDisplay.restype = C.c_void_p; x.XDefaultRootWindow.restype = C.c_ulong
d = C.c_void_p(x.XOpenDisplay(None)); r = x.XGrabKeyboard(d, C.c_ulong(x.XDefaultRootWindow(d)), 1, 1, 1, C.c_ulong(0))
if r == 0: x.XUngrabKeyboard(d, C.c_ulong(0)); x.XSync(d, 0)
print(1 if r == 1 else 0)
