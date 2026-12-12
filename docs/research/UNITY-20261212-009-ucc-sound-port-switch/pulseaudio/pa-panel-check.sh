#!/bin/bash
# UNITY-20261212-009: Sound panel under PulseAudio (run as mike over ssh, session unlocked on seat0).
# Opens unity-control-center's Sound panel with fatal CRITICALs, drives PulseAudio events while it is open, and
# reports whether the panel survived and what it logged.
export LANG=C LC_ALL=C XDG_RUNTIME_DIR=/run/user/$(id -u)
export DBUS_SESSION_BUS_ADDRESS=unix:path=$XDG_RUNTIME_DIR/bus
OUT=${1:-$HOME/pa-panel}
mkdir -p "$OUT"
echo "seat0 session: $(loginctl show-session $(loginctl list-sessions --no-legend | awk '$4=="seat0" && $6=="user"{print $1}') -p Active -p LockedHint | tr '\n' ' ') vt=$(cat /sys/class/tty/tty0/active)"
T0=$(date +%s); date -u; dpkg-query -W -f '${Package} ${Version}\n' unity-control-center libunity-control-center1 pulseaudio
pactl info | grep -E 'Server (Name|Version)|Default (Sink|Source)'
echo "== sinks and ports"; pactl list sinks | grep -E '^Sink|Name:|Active Port|^\s+[a-z].*: .*\(type' | head -20
echo "G_DEBUG=${PANEL_GDEBUG:-unset}"
systemd-run --user --collect --unit=ucc-sound-test -E DISPLAY=:0 -E XAUTHORITY=$HOME/.Xauthority \
  ${PANEL_GDEBUG:+-E G_DEBUG=$PANEL_GDEBUG} -E XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu unity-control-center sound
sleep 6
P=$(systemctl --user show ucc-sound-test -p MainPID --value); echo "panel pid $P"
DISPLAY=:0 XAUTHORITY=$HOME/.Xauthority import -window root "$OUT/panel-open.png" 2>/dev/null || true
step() { echo "-- $1"; sleep 3; echo "   panel: $(systemctl --user show ucc-sound-test -p ActiveState -p SubState -p MainPID | tr '\n' ' ')"; }
S=$(pactl get-default-sink)
ports() { python3 $HOME/paparse.py "$1" "$2"; }
for port in $(ports sinks "$S"); do
  pactl set-sink-port "$S" "$port" && step "set-sink-port $port"; done
pactl set-sink-volume "$S" 60% && step "volume 60%"
pactl set-sink-volume "$S" 75% && step "volume 75%"
M1=$(pactl load-module module-null-sink sink_name=test_null sink_properties=device.description=TestNull) && step "load null-sink ($M1)"
pactl set-default-sink test_null && step "default -> null sink"
pactl set-default-sink "$S" && step "default -> $S"
M2=$(pactl load-module module-remap-sink sink_name=test_remap master="$S") && step "load remap-sink (cardless, $M2)"
pactl unload-module "$M2" && step "unload remap-sink"
pactl unload-module "$M1" && step "unload null-sink"
SRC=$(pactl get-default-source)
for port in $(ports sources "$SRC"); do
  pactl set-source-port "$SRC" "$port" && step "set-source-port $port"; done
C=$(pactl list cards short | awk 'NR==1{print $2}')
ACT=$(pactl list cards | awk '/Active Profile:/{print $3; exit}')
for prof in ${PROFILES:-$(python3 $HOME/paparse.py cards | grep -v '^off$' | head -4) off "$ACT"}; do
  pactl set-card-profile "$C" "$prof" && step "card profile $prof"; done
systemctl --user restart pulseaudio.service && step "pulseaudio restarted"
sleep 4; step "after restart settle"
DISPLAY=:0 XAUTHORITY=$HOME/.Xauthority import -window root "$OUT/panel-end.png" 2>/dev/null || true
echo "== result"; systemctl --user show ucc-sound-test -p ActiveState -p SubState -p Result -p ExecMainStatus | tr '\n' ' '; echo
echo "== panel log (CRITICAL/WARNING/ERROR)"
journalctl --user --no-pager -o cat -u ucc-sound-test.service --since "@$T0" | grep -vE '^(Started|Stopping|Stopped) ' | sort | uniq -c
echo "== apport/coredump"; ls /var/crash 2>/dev/null | grep -i control; coredumpctl --no-pager list unity-control-center 2>/dev/null | tail -2
systemctl --user stop ucc-sound-test 2>/dev/null; true
