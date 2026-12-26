#!/bin/bash
# greetrow.sh TAG - test machine, as mike over ssh, session open and unlocked (UNITY-20261225-005; from greetrow.sh of UNITY-20261223-014): the
# login screen's keyboard. Logs the session out, then on the greeter's own X display reads the layouts and the active
# group (as root, with the display's authority file), presses the switch keys one after another and reads the group
# after each, then types the password (digits) and waits for the session. Keys by position on a uinput keyboard.
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4; export LC_ALL=C DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
I=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0"{print $1}')
export DISPLAY=$(loginctl show-session "$I" -p Display --value)
[ -n "$I" ] || { echo "$1 STOP no session"; exit 1; }
echo "== $1: system keyboard: $(grep -E '^XKB(LAYOUT|VARIANT|OPTIONS)' /etc/default/keyboard | tr '\n' ' '); user's sources $(gsettings get org.gnome.desktop.input-sources sources); accounts service InputSources: $(busctl get-property org.freedesktop.Accounts /org/freedesktop/Accounts/User1000 org.freedesktop.Accounts.User InputSources | cut -c1-80)"
echo "  session before: $(python3 kb.py group)"
gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1 >/dev/null
for i in $(seq 300); do loginctl show-session "$I" >/dev/null 2>&1 || break; sleep 0.1; done
for i in $(seq 100); do loginctl list-sessions --no-legend | grep -q "lightdm.*greeter" && break; sleep 0.2; done; sleep 5
D=$(ps -eo args | grep -E "^/usr/lib/xorg/Xorg " | grep -oE " :[0-9]+ " | head -1 | tr -d " "); A=/var/run/lightdm/root/$D
G() { S env DISPLAY=$D XAUTHORITY=$A python3 -c '
import ctypes, subprocess
X = ctypes.CDLL("libX11.so.6"); X.XOpenDisplay.restype = ctypes.c_void_p
d = X.XOpenDisplay(None); b = ctypes.create_string_buffer(64); X.XkbGetState(ctypes.c_void_p(d), 0x100, b)
q = subprocess.run(["setxkbmap", "-query"], capture_output=True, text=True).stdout
lay = [l.split()[1] for l in q.splitlines() if l.startswith("layout")]; opt = [l.split()[1] for l in q.splitlines() if l.startswith("options")]
print("group %d of layouts %s options %s" % (b.raw[0], lay[0] if lay else "?", opt[0] if opt else "none"))'; }
echo "  greeter on display $D (VT $(cat /sys/class/tty/tty0/active)): $(G)"
echo "  greeter processes: $(ps -eo user,args | grep -iE "greeter|indicator" | grep -v grep | awk '{print $1":"$2}' | sort | uniq -c | tr "\n" ";" | cut -c1-400)"
python3 kb.py key super+space sleep:1; echo "  after Super+Space:  $(G)"
python3 kb.py key super+space sleep:1; echo "  after Super+Space:  $(G)"
python3 kb.py key ctrl+shift sleep:1; echo "  after Ctrl+Shift:   $(G)"
python3 kb.py key alt+shift sleep:1; echo "  after Alt+Shift:    $(G)"
python3 kb.py key capslock sleep:1; echo "  after Caps Lock:    $(G)"; python3 kb.py key capslock sleep:0.5
S env DISPLAY=$D XAUTHORITY=$A import -window root /home/mike/p4/$1-greeter.png 2>/dev/null || S env DISPLAY=$D XAUTHORITY=$A xwd -root -silent -out /home/mike/p4/$1-greeter.xwd
echo "  group when the password is typed: $(G)"
python3 kb.py key type:2020 enter
for i in $(seq 150); do pidof compiz >/dev/null && break; sleep 0.2; done; sleep 12
J=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0"{print $1}')
echo "  after typing the password: session ${J:-none}; session layout $(python3 kb.py group 2>&1 | tail -1); sources $(gsettings get org.gnome.desktop.input-sources sources) current $(gsettings get org.gnome.desktop.input-sources current)"
