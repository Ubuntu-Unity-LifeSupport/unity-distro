#!/bin/bash
# lockrow.sh TAG LAYOUT - test machine, as mike, session unlocked (UNITY-20261225-005; from lockrow.sh of UNITY-20261223-014): the lock screen's
# keyboard. Makes LAYOUT active in the session, locks with Ctrl+Alt+L, then on the lock screen's own X display reads the
# layouts and the active group (as root, with the display's authority file), presses the switch keys one after another
# (Super+Space, Ctrl+Shift, Alt+Shift), reading the group after each, then types the password. Keys by position on a
# uinput keyboard.
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4; export LC_ALL=C
I=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0"{print $1}')
export DISPLAY=$(loginctl show-session "$I" -p Display --value)
for i in 1 2 3; do [ "$(python3 kb.py group | awk '{print $4}')" = "$2" ] && break; python3 kb.py key super+space sleep:1; done
echo "== $1: session layout $(python3 kb.py group); sources $(DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus gsettings get org.gnome.desktop.input-sources sources)"
python3 kb.py key ctrl+alt+l; sleep 5
echo "  locked: $(loginctl show-session $I -p LockedHint --value), VT $(cat /sys/class/tty/tty0/active)"
D=$(ps -eo args | grep -E "^/usr/lib/xorg/Xorg .* vt8" | grep -oE " :[0-9]+ " | head -1 | tr -d " "); A=/var/run/lightdm/root/$D
G() { S env DISPLAY=$D XAUTHORITY=$A python3 -c '
import ctypes, subprocess
X = ctypes.CDLL("libX11.so.6"); X.XOpenDisplay.restype = ctypes.c_void_p
d = X.XOpenDisplay(None); b = ctypes.create_string_buffer(64); X.XkbGetState(ctypes.c_void_p(d), 0x100, b)
q = subprocess.run(["setxkbmap", "-query"], capture_output=True, text=True).stdout
lay = [l.split()[1] for l in q.splitlines() if l.startswith("layout")]; opt = [l.split()[1] for l in q.splitlines() if l.startswith("options")]
print("group %d of layouts %s options %s" % (b.raw[0], lay[0] if lay else "?", opt[0] if opt else "none"))'; }
echo "  lock screen display $D: $(G)"
echo "  greeter processes: $(ps -eo user,args | grep -iE "greeter|indicator" | grep -v grep | awk '{print $1":"$2}' | sort | uniq -c | tr "\n" ";" | cut -c1-400)"
python3 kb.py key super+space sleep:1; echo "  after Super+Space:  $(G)"
python3 kb.py key ctrl+shift sleep:1; echo "  after Ctrl+Shift:   $(G)"
python3 kb.py key alt+shift sleep:1; echo "  after Alt+Shift:    $(G)"
python3 kb.py key shift+shift sleep:0.2 down:shift down:rshift sleep:0.2 up:rshift up:shift sleep:1; echo "  after both Shifts:  $(G)"
echo "  greeter settings: $(S -u lightdm dbus-run-session gsettings list-recursively com.canonical.unity-greeter 2>/dev/null | grep -iE "layout|keyboard|indicator" | tr '\n' ';' | cut -c1-300)"
sleep 1; python3 kb.py key type:2020 enter; sleep 6
echo "  after typing the password: locked $(loginctl show-session $I -p LockedHint --value), VT $(cat /sys/class/tty/tty0/active), session layout $(python3 kb.py group)"
