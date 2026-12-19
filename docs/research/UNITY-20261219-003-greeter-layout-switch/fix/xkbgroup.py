#!/usr/bin/python3
# xkbgroup.py - UNITY-20261219-003 on target2 (as root, DISPLAY and XAUTHORITY of the greeter's X server): print the
# active xkb group (0 = first layout, 1 = second) with XkbGetState on the core keyboard. Read-only.
import ctypes, ctypes.util, sys

class XkbStateRec(ctypes.Structure):
    _fields_ = [("group", ctypes.c_ubyte), ("locked_group", ctypes.c_ubyte), ("base_group", ctypes.c_ushort),
                ("latched_group", ctypes.c_ushort), ("mods", ctypes.c_ubyte), ("base_mods", ctypes.c_ubyte),
                ("latched_mods", ctypes.c_ubyte), ("locked_mods", ctypes.c_ubyte), ("compat_state", ctypes.c_ubyte),
                ("grab_mods", ctypes.c_ubyte), ("compat_grab_mods", ctypes.c_ubyte), ("lookup_mods", ctypes.c_ubyte),
                ("compat_lookup_mods", ctypes.c_ubyte), ("ptr_buttons", ctypes.c_ushort)]

x11 = ctypes.cdll.LoadLibrary(ctypes.util.find_library("X11"))
x11.XOpenDisplay.restype = ctypes.c_void_p
dpy = x11.XOpenDisplay(None)
if not dpy:
    sys.exit("cannot open display")
st = XkbStateRec()
rc = x11.XkbGetState(ctypes.c_void_p(dpy), 0x100, ctypes.byref(st))
print(f"xkb group {st.group} (locked {st.locked_group}), rc {rc}")
