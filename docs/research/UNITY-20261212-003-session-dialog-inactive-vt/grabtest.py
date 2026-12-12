#!/usr/bin/python3
# grabtest.py - UNITY-20261212-003: is the keyboard or pointer actively grabbed by another client right now?
# An ordinary X client asks for each grab on the root window and releases it at once. Prints the X status:
# 0 GrabSuccess (nobody holds it), 1 AlreadyGrabbed (another client does), 3 GrabNotViewable, 4 GrabFrozen.
from Xlib import X, display
d = display.Display()
r = d.screen().root
k = r.grab_keyboard(True, X.GrabModeAsync, X.GrabModeAsync, X.CurrentTime)
if k == X.GrabSuccess:
    d.ungrab_keyboard(X.CurrentTime)
p = r.grab_pointer(True, 0, X.GrabModeAsync, X.GrabModeAsync, X.NONE, X.NONE, X.CurrentTime)
if p == X.GrabSuccess:
    d.ungrab_pointer(X.CurrentTime)
d.sync()
f = d.get_input_focus().focus
print("  grabtest: keyboard %d, pointer %d; X focus 0x%x" % (k, p, f.id if hasattr(f, "id") else f))
