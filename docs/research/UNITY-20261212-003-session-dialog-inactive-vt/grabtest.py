#!/usr/bin/python3
# grabtest.py [hold SECONDS] - UNITY-20261212-003: is the keyboard or pointer actively grabbed by another client now?
# An ordinary X client asks for each grab on the root window. Without arguments it releases them at once and prints the
# X status: 0 GrabSuccess (nobody holds it), 1 AlreadyGrabbed (another client does), 3 GrabNotViewable, 4 GrabFrozen.
# With "hold N" it keeps the grabs it got for N seconds (standing in for another client's grab, e.g. an open menu).
import sys, time
from Xlib import X, display
d = display.Display()
r = d.screen().root
k = r.grab_keyboard(True, X.GrabModeAsync, X.GrabModeAsync, X.CurrentTime)
p = r.grab_pointer(True, 0, X.GrabModeAsync, X.GrabModeAsync, X.NONE, X.NONE, X.CurrentTime)
d.sync()
if len(sys.argv) == 3 and sys.argv[1] == "hold":
    print("  grabtest hold: keyboard %d, pointer %d at %s" % (k, p, time.strftime("%H:%M:%S", time.gmtime())), flush=True)
    time.sleep(float(sys.argv[2]))
if k == X.GrabSuccess:
    d.ungrab_keyboard(X.CurrentTime)
if p == X.GrabSuccess:
    d.ungrab_pointer(X.CurrentTime)
d.sync()
f = d.get_input_focus().focus
print("  grabtest: keyboard %d, pointer %d; X focus 0x%x" % (k, p, f.id if hasattr(f, "id") else f))
