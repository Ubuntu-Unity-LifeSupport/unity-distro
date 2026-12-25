#!/bin/bash
# row.sh MODE TAG - test machine, as mike over ssh, session open and unlocked (UNITY-20261223-002).
# MODE plain: log out.  MODE bubble: first one step of volume through the indicator's own "scroll" action (as the mouse
# wheel on the panel icon does), so that its volume bubble has been shown, then log out.
# MODE onscreen: one step of volume and the logout 0.3 s later, while the bubble is on screen.
# Prints how long indicator-sound.service took to stop, what it and the notification service logged, and the calls to
# org.freedesktop.Notifications seen by a passive bus monitor. Then logs in again and waits 25 s.
S() { echo 2020 | sudo -S -p "" "$@"; }
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
D=/home/mike/p1223; M=$D/$2.mon
I=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0"{print $1}')
[ -n "$I" ] || { echo "$2 STOP no session"; exit 1; }
[ "$(loginctl show-session "$I" -p LockedHint --value)" = no ] && [ "$(cat /sys/class/tty/tty0/active)" = tty7 ] || { echo "$2 STOP locked or other VT"; exit 1; }
P=$(pidof indicator-sound-service); N=$(pidof notify-osd)
dbus-monitor --session --profile "interface=org.freedesktop.Notifications" > "$M" 2>&1 & MP=$!
sleep 0.5
if [ "$1" = bubble ]; then
  gdbus call --session --dest com.canonical.indicator.sound --object-path /com/canonical/indicator/sound --method org.gtk.Actions.Activate scroll "[<1>]" "{}" >/dev/null
  sleep 1.5
  gdbus call --session --dest com.canonical.indicator.sound --object-path /com/canonical/indicator/sound --method org.gtk.Actions.Activate scroll "[<-1>]" "{}" >/dev/null
  sleep 1
fi
if [ "$1" = onscreen ]; then
  gdbus call --session --dest com.canonical.indicator.sound --object-path /com/canonical/indicator/sound --method org.gtk.Actions.Activate scroll "[<1>]" "{}" >/dev/null
  sleep 0.3
fi
B=$(grep -c "Notify$" "$M")
a=$(date +%s.%N)
gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1 >/dev/null
for i in $(seq 600); do loginctl show-session "$I" >/dev/null 2>&1 || break; [ "$(loginctl show-session "$I" -p State --value)" = closing ] && break; sleep 0.1; done
c=$(date +%s.%N)
for i in $(seq 1000); do [ "$(systemctl --user is-active indicator-sound.service)" = active ] || [ -d /proc/"$P" ] || break; [ -d /proc/"$P" ] || break; sleep 0.1; done
sleep 2; kill "$MP" 2>/dev/null
python3 - "$1" "$2" "$a" "$c" "$P" "$N" "$B" "$M" <<'EOF'
import json, subprocess, sys
mode, tag, a, c, pid, npid, shown, mon = sys.argv[1:9]; a = float(a); c = float(c)
out = subprocess.run(['journalctl', '--no-pager', '-o', 'json', '--since', '@%d' % (a - 1), '_UID=1000'], capture_output=True, text=True).stdout
t0 = t1 = n0 = n1 = None; said = []
for l in out.splitlines():
    try: d = json.loads(l)
    except ValueError: continue
    m = d.get('MESSAGE', ''); t = int(d['__REALTIME_TIMESTAMP']) / 1e6
    if not isinstance(m, str) or t < a: continue
    if m.startswith('Stopping indicator-sound.service'): t0 = t
    elif m.startswith('Stopped indicator-sound.service') and t0: t1 = t1 or t
    elif 'notify' in m and m.startswith('Stopping app-notify'): n0 = t
    elif 'notify' in m and m.startswith('Stopped app-notify') and n0: n1 = n1 or t
    if d.get('_PID') == pid or 'indicator-sound.service:' in m: said.append('%+.2f %s' % (t - a, m[:110]))
calls = []
for l in open(mon, errors='replace'):
    if l.startswith('#'): continue
    f = l.split('\t')
    if len(f) > 7 and float(f[1]) >= a: calls.append('%+.2f %s %s -> %s %s' % (float(f[1]) - a, f[0], f[3], f[4], f[7].strip()))
f = lambda x: 'none' if x is None else '%+.2f' % (x - a)
ver = subprocess.run(['dpkg-query','-W','-f','${Version}','indicator-sound'],capture_output=True,text=True).stdout
print('%s %-6s bubbles shown before %s | session closing %+.2f s | indicator-sound stop asked %s, stopped %s, took %s s | notify-osd stop asked %s, stopped %s' % (
    tag, mode, shown, c - a, f(t0), f(t1), 'none' if None in (t0, t1) else '%.2f' % (t1 - t0), f(n0), f(n1)))
print('   installed: indicator-sound', ver)
for s in said[:6]: print('   journal:', s)
for s in calls[:8]: print('   bus:', s)
EOF
sleep 6
for i in $(seq 100); do loginctl list-sessions --no-legend | grep -q "lightdm.*greeter" && break; sleep 0.2; done; sleep 3
S python3 $D/key.py 2020
for i in $(seq 200); do pidof compiz >/dev/null && break; sleep 0.2; done
pidof compiz >/dev/null || { echo "$2 STOP no login"; exit 1; }
sleep 25
