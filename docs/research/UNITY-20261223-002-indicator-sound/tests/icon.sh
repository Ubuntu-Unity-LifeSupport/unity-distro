#!/bin/bash
# icon.sh TAG - test machine, as mike, session open and unlocked (UNITY-20261223-002, A6a): which icon does the indicator
# send with its volume bubble? Four steps through the indicator's own "scroll" action, each from a set volume:
#   10% +1 step -> expected icon audio-volume-low     50% +1 -> audio-volume-medium
#   90% +1 step -> expected icon audio-volume-high     3% -1 -> audio-volume-muted (volume 0)
# A passive bus monitor records the Notify calls; a screenshot of the bubble corner is taken 1.2 s after each step.
# Restores the volume and mute state it found.
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority
D=/home/mike/p1223; M=$D/$1.notify; T=$D/$1.marks; : > "$T"
V=$(pactl get-sink-volume @DEFAULT_SINK@ | grep -o '[0-9]*%' | head -1); U=$(pactl get-sink-mute @DEFAULT_SINK@ | awk '{print $2}')
P=$(pidof indicator-sound-service)
echo "$1 indicator $(dpkg-query -W -f '${Version}' indicator-sound) pid $P, its binary or libnotify deleted in maps: $(grep -E 'indicator-sound-service|libnotify' /proc/$P/maps | grep -c '(deleted)'); libnotify4 $(dpkg-query -W -f '${Version}' libnotify4); volume found $V mute $U"
dbus-monitor --session "interface=org.freedesktop.Notifications,member=Notify" > "$M" 2>&1 & MP=$!
sleep 0.5
step() { pactl set-sink-volume @DEFAULT_SINK@ "$1"; sleep 1.5; echo "$(date +%s.%N) $1 $2 $3" >> "$T"
  gdbus call --session --dest com.canonical.indicator.sound --object-path /com/canonical/indicator/sound --method org.gtk.Actions.Activate scroll "[<$2>]" "{}" >/dev/null; sleep 1.2
  gnome-screenshot -f "$D/$TAG-$3.png" 2>/dev/null; sleep 6; }
TAG=$1; step 10% 1 low; step 50% 1 medium; step 90% 1 high; step 3% -1 muted
kill $MP; pactl set-sink-volume @DEFAULT_SINK@ "$V"; pactl set-sink-mute @DEFAULT_SINK@ "$U"
python3 - "$M" "$T" <<'EOF'
import re, sys
calls = []
for part in re.split(r'(?=^method call)', open(sys.argv[1], errors='replace').read(), flags=re.M):
    m = re.match(r'method call time=([0-9.]+) .*member=Notify', part)
    if not m: continue
    s = re.findall(r'^   string "(.*)"', part, re.M); h = re.findall(r'string "(image-path|image_path|image-data|icon_data)"', part)
    v = re.search(r'string "value"\s+variant\s+int32 (-?\d+)', part)
    calls.append((float(m.group(1)), s[1], v.group(1) if v else '-', h))
marks = [l.split() for l in open(sys.argv[2])]
for i, (t, vol, d, name) in enumerate(marks):
    t = float(t); e = float(marks[i + 1][0]) if i + 1 < len(marks) else 9e18
    mine = [c for c in calls if t <= c[0] < e]
    print('  from %s, step %s, expected audio-volume-%s: %d Notify call(s)' % (vol, d, name, len(mine)))
    for c in mine: print('      app_icon %r value %s image hints %s' % (c[1], c[2], c[3] or 'none'))
EOF
